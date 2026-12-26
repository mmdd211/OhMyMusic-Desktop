#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use serde_json::{json, Value};
use std::{
    env,
    fs::{File, OpenOptions},
    io::{BufRead, BufReader, Write},
    os::windows::process::CommandExt,
    path::Path,
    process::{Child, Command, Stdio},
    sync::Mutex,
    thread,
    time::{Duration, SystemTime, UNIX_EPOCH},
};
use tauri::{Manager, RunEvent, State};

#[derive(Default)]
struct Player {
    child: Option<Child>,
    connection: Option<BufReader<File>>,
    request: u64,
    loaded: bool,
}

impl Player {
    fn connect(&mut self) -> Result<(), String> {
        if self.connection.is_some() {
            return Ok(());
        }
        let executable = env::var_os("OHM_PROBE_MPV").ok_or("Set OHM_PROBE_MPV")?;
        let now = SystemTime::now().duration_since(UNIX_EPOCH).map_err(|err| err.to_string())?;
        let pipe = format!(r"\\.\pipe\ohmymusic-probe-{}-{}", std::process::id(), now.as_nanos());
        let child = Command::new(executable)
            .args(["--no-config", "--idle=yes", "--no-video", "--audio-fallback-to-null=no",
                   "--volume=15", "--no-terminal", &format!("--input-ipc-server={pipe}")])
            .creation_flags(0x08000000)
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|err| err.to_string())?;
        self.child = Some(child);
        for _ in 0..60 {
            if let Ok(stream) = OpenOptions::new().read(true).write(true).open(&pipe) {
                self.connection = Some(BufReader::new(stream));
                return Ok(());
            }
            thread::sleep(Duration::from_millis(50));
        }
        self.close();
        Err("mpv IPC did not become ready".into())
    }

    fn command(&mut self, command: Value) -> Result<Value, String> {
        let stream = self.connection.as_mut().ok_or("mpv is disconnected")?;
        self.request += 1;
        let request = json!({"command": command, "request_id": self.request});
        writeln!(stream.get_mut(), "{request}").map_err(|err| err.to_string())?;
        let mut line = String::new();
        loop {
            line.clear();
            if stream.read_line(&mut line).map_err(|err| err.to_string())? == 0 {
                return Err("mpv IPC closed".into());
            }
            let reply: Value = serde_json::from_str(&line).map_err(|err| err.to_string())?;
            if reply["request_id"] != self.request {
                continue;
            }
            return match reply["error"].as_str() {
                Some("success") => Ok(reply["data"].clone()),
                Some("property unavailable") => Ok(Value::Null),
                _ => Err(format!("mpv: {}", reply["error"])),
            };
        }
    }

    fn toggle(&mut self) -> Result<(), String> {
        if self.loaded {
            self.command(json!(["cycle", "pause"]))?;
            return Ok(());
        }
        let fixture = env::var("OHM_PROBE_AUDIO").map_err(|_| "Set OHM_PROBE_AUDIO")?;
        if !Path::new(&fixture).is_file() {
            return Err("Test audio is missing".into());
        }
        self.connect()?;
        self.command(json!(["loadfile", fixture]))?;
        self.loaded = true;
        Ok(())
    }

    fn status(&mut self) -> Result<String, String> {
        if !self.loaded {
            return Ok("Ready for test playback".into());
        }
        if self.command(json!(["get_property", "idle-active"]))? == true {
            self.loaded = false;
            return Ok("Playback ended".into());
        }
        let position = self.command(json!(["get_property", "time-pos"]))?.as_f64().unwrap_or(0.0);
        let paused = self.command(json!(["get_property", "pause"]))? == true;
        let backend = self.command(json!(["get_property", "current-ao"]))?;
        let mode = if paused { "Paused" } else { "Playing" };
        Ok(format!("{mode}  ·  {position:.1} s  ·  {}", backend.as_str().unwrap_or("opening")))
    }

    fn close(&mut self) {
        if let Some(mut child) = self.child.take() {
            let _ = child.kill();
            let _ = child.wait();
        }
        self.connection = None;
        self.loaded = false;
    }
}

#[tauri::command]
async fn toggle(state: State<'_, Mutex<Player>>) -> Result<(), String> {
    state.lock().map_err(|err| err.to_string())?.toggle()
}

#[tauri::command]
async fn seek(state: State<'_, Mutex<Player>>) -> Result<(), String> {
    let mut player = state.lock().map_err(|err| err.to_string())?;
    if player.loaded {
        player.command(json!(["seek", 5, "relative"]))?;
    }
    Ok(())
}

#[tauri::command]
async fn status(state: State<'_, Mutex<Player>>) -> Result<String, String> {
    state.lock().map_err(|err| err.to_string())?.status()
}

fn main() {
    tauri::Builder::default()
        .manage(Mutex::new(Player::default()))
        .invoke_handler(tauri::generate_handler![toggle, seek, status])
        .build(tauri::generate_context!())
        .expect("build Tauri probe")
        .run(|app, event| {
            if matches!(event, RunEvent::Exit) {
                if let Ok(mut player) = app.state::<Mutex<Player>>().lock() {
                    player.close();
                }
            }
        });
}
