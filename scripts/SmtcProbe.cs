using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Threading.Tasks;
using System.Windows.Forms;
using Windows.Media;
using Windows.Media.Control;

[ComImport]
[Guid("ddb0472d-c911-4a1f-86d9-dc3d71a95f5a")]
[InterfaceType(ComInterfaceType.InterfaceIsIInspectable)]
internal interface IMediaControlsForWindow
{
    [return: MarshalAs(UnmanagedType.IInspectable)]
    object GetForWindow(IntPtr handle, [In] ref Guid interfaceId);
}

internal sealed class SmtcProbe : Form
{
    private readonly string fixtureName = "OhMyMusic-SMTC-" + Guid.NewGuid().ToString("N");
    private readonly TaskCompletionSource<bool> pause = new TaskCompletionSource<bool>();
    private SystemMediaTransportControls controls;

    [STAThread]
    private static void Main()
    {
        using (var form = new SmtcProbe())
        {
            form.Text = "OhMyMusic SMTC probe";
            form.ShowInTaskbar = true;
            Application.Run(form);
        }
    }

    protected override async void OnShown(EventArgs args)
    {
        base.OnShown(args);
        try
        {
            var interfaceId = new Guid("99fa3ff4-1742-42a6-902e-087d41f965ec");
            var activation = WindowsRuntimeMarshal.GetActivationFactory(typeof(SystemMediaTransportControls));
            var interop = (IMediaControlsForWindow)activation;
            controls = (SystemMediaTransportControls)interop.GetForWindow(Handle, ref interfaceId);
            controls.IsEnabled = true;
            controls.IsPlayEnabled = true;
            controls.IsPauseEnabled = true;
            controls.DisplayUpdater.Type = MediaPlaybackType.Music;
            controls.DisplayUpdater.MusicProperties.Title = fixtureName;
            controls.DisplayUpdater.MusicProperties.Artist = "OhMyMusic validation";
            controls.DisplayUpdater.Update();
            controls.PlaybackStatus = MediaPlaybackStatus.Playing;
            controls.ButtonPressed += (sender, pressed) =>
            {
                if (pressed.Button == SystemMediaTransportControlsButton.Pause)
                {
                    sender.PlaybackStatus = MediaPlaybackStatus.Paused;
                    pause.TrySetResult(true);
                }
            };
            var manager = await System.WindowsRuntimeSystemExtensions.AsTask<GlobalSystemMediaTransportControlsSessionManager>(GlobalSystemMediaTransportControlsSessionManager.RequestAsync());
            var session = await FindSession(manager);
            if (session == null) throw new InvalidOperationException("Session not found in system media manager");
            Console.WriteLine("SMTC: Win32 host published a system media session");

            Hide();
            await Task.Delay(350);
            var hiddenSession = await FindSession(manager);
            if (hiddenSession == null) throw new InvalidOperationException("System session disappeared while the window was hidden");
            if (!await System.WindowsRuntimeSystemExtensions.AsTask(hiddenSession.TryPauseAsync())) throw new InvalidOperationException("System pause was rejected");
            if (await Task.WhenAny(pause.Task, Task.Delay(2500)) != pause.Task)
                throw new InvalidOperationException("No button callback reached the host");
            Console.WriteLine("SMTC: targeted system pause reached the hidden host");
        }
        catch (Exception error)
        {
            Environment.ExitCode = 1;
            Console.Error.WriteLine(error);
        }
        finally
        {
            if (controls != null) controls.IsEnabled = false;
            Close();
        }
    }

    private async Task<GlobalSystemMediaTransportControlsSession> FindSession(GlobalSystemMediaTransportControlsSessionManager manager)
    {
        for (var attempt = 0; attempt < 12; attempt++)
        {
            foreach (var session in manager.GetSessions())
            {
                var properties = await System.WindowsRuntimeSystemExtensions.AsTask<GlobalSystemMediaTransportControlsSessionMediaProperties>(session.TryGetMediaPropertiesAsync());
                if (properties.Title == fixtureName) return session;
            }
            await Task.Delay(200);
        }
        return null;
    }
}
