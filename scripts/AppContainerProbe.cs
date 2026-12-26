using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Text;

internal static class AppContainerProbe
{
    [StructLayout(LayoutKind.Sequential)]
    private struct SecurityCapabilities
    {
        public IntPtr Sid, Capabilities;
        public int Count, Reserved;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct StartupInfo
    {
        public int Size;
        public IntPtr Reserved, Desktop, Title;
        public int X, Y, XSize, YSize, XCountChars, YCountChars, Fill, Flags;
        public short ShowWindow, ReservedBytes;
        public IntPtr MoreReserved, Input, Output, Error;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct StartupInfoEx
    {
        public StartupInfo Info;
        public IntPtr Attributes;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct ProcessInfo
    {
        public IntPtr Process, Thread;
        public int ProcessId, ThreadId;
    }

    [DllImport("userenv.dll", CharSet = CharSet.Unicode)]
    private static extern int CreateAppContainerProfile(string name, string display, string description, IntPtr capabilities, int count, out IntPtr sid);
    [DllImport("userenv.dll", CharSet = CharSet.Unicode)]
    private static extern int DeleteAppContainerProfile(string name);
    [DllImport("advapi32.dll")] private static extern IntPtr FreeSid(IntPtr sid);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attribute, IntPtr value, IntPtr size, IntPtr previous, IntPtr returned);
    [DllImport("kernel32.dll")] private static extern void DeleteProcThreadAttributeList(IntPtr list);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern bool CreateProcess(string application, StringBuilder command, IntPtr processAttrs, IntPtr threadAttrs, bool inheritHandles, int flags, IntPtr environment, string directory, ref StartupInfoEx startup, out ProcessInfo process);
    [DllImport("kernel32.dll")] private static extern uint WaitForSingleObject(IntPtr handle, uint milliseconds);
    [DllImport("kernel32.dll")] private static extern bool GetExitCodeProcess(IntPtr process, out uint code);
    [DllImport("kernel32.dll")] private static extern bool TerminateProcess(IntPtr process, uint code);
    [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr handle);

    private static int Main(string[] arguments)
    {
        if (arguments.Length == 4 && arguments[0] == "worker")
            return Worker(arguments[1], arguments[2], int.Parse(arguments[3]));

        string program = Process.GetCurrentProcess().MainModule.FileName;
        string root = Path.GetDirectoryName(program);
        var allowedDirectory = Directory.CreateDirectory(Path.Combine(root, "allowed"));
        string allowed = Path.Combine(allowedDirectory.FullName, "fixture.txt");
        string privateFixture = Path.Combine(root, "private-fixture.txt");
        File.WriteAllText(allowed, "allowed");
        File.WriteAllText(privateFixture, "private");

        var listener = new TcpListener(IPAddress.Loopback, 0);
        listener.Start();
        string name = "OhMyMusic-Probe-" + Guid.NewGuid().ToString("N");
        IntPtr sid = IntPtr.Zero;
        string worker = String.Format("worker \"{0}\" \"{1}\" {2}", allowed, privateFixture, ((IPEndPoint)listener.LocalEndpoint).Port);
        try
        {
            using (var normal = Process.Start(new ProcessStartInfo(program, worker) { UseShellExecute = false, CreateNoWindow = true }))
            {
                if (!normal.WaitForExit(5000) || normal.ExitCode != 7)
                    throw new InvalidOperationException("Normal worker could not access all test resources");
            }
            Marshal.ThrowExceptionForHR(CreateAppContainerProfile(name, name, name, IntPtr.Zero, 0, out sid));
            var identity = new SecurityIdentifier(sid);
            var workerExe = new FileInfo(Path.Combine(allowedDirectory.FullName, "Worker.exe"));
            File.Copy(program, workerExe.FullName, true);
            var acl = allowedDirectory.GetAccessControl();
            acl.AddAccessRule(new FileSystemAccessRule(identity, FileSystemRights.ReadAndExecute,
                InheritanceFlags.ContainerInherit | InheritanceFlags.ObjectInherit, PropagationFlags.None, AccessControlType.Allow));
            allowedDirectory.SetAccessControl(acl);

            uint found = StartRestricted(workerExe.FullName, allowedDirectory.FullName, worker, sid);
            if (found != 1)
                throw new InvalidOperationException(String.Format("AppContainer test expected only the allowed fixture, got exit code 0x{0:X}", found));

            Console.WriteLine("AppContainer: allowed fixture readable; private fixture and direct loopback denied (normal control passed)");
            return 0;
        }
        catch (Exception error)
        {
            Console.Error.WriteLine(error);
            return 1;
        }
        finally
        {
            if (sid != IntPtr.Zero)
            {
                DeleteAppContainerProfile(name);
                FreeSid(sid);
            }
            listener.Stop();
        }
    }

    private static int Worker(string allowed, string privateFixture, int port)
    {
        int access = Readable(allowed) ? 1 : 0;
        if (Readable(privateFixture)) access |= 2;
        try
        {
            using (var client = new TcpClient())
            {
                if (client.ConnectAsync(IPAddress.Loopback, port).Wait(1500) && client.Connected)
                    access |= 4;
            }
        }
        catch (AggregateException error)
        {
            if (!(error.GetBaseException() is SocketException)) throw;
        }
        catch (SocketException) { }
        return access;
    }

    private static bool Readable(string path)
    {
        try { return File.ReadAllText(path).Length != 0; }
        catch (UnauthorizedAccessException) { return false; }
        catch (IOException) { return false; }
    }

    private static uint StartRestricted(string program, string directory, string arguments, IntPtr sid)
    {
        IntPtr listSize = IntPtr.Zero;
        InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref listSize);
        IntPtr attributes = Marshal.AllocHGlobal(listSize);
        int capabilitySize = Marshal.SizeOf(typeof(SecurityCapabilities));
        IntPtr capabilities = Marshal.AllocHGlobal(capabilitySize);
        bool initialized = false;
        try
        {
            Require(InitializeProcThreadAttributeList(attributes, 1, 0, ref listSize));
            initialized = true;
            Marshal.StructureToPtr(new SecurityCapabilities { Sid = sid }, capabilities, false);
            Require(UpdateProcThreadAttribute(attributes, 0, new IntPtr(0x00020009), capabilities, new IntPtr(capabilitySize), IntPtr.Zero, IntPtr.Zero));

            var startup = new StartupInfoEx { Info = new StartupInfo { Size = Marshal.SizeOf(typeof(StartupInfoEx)) }, Attributes = attributes };
            var command = new StringBuilder("\"" + program + "\" " + arguments);
            ProcessInfo process;
            Require(CreateProcess(program, command, IntPtr.Zero, IntPtr.Zero, false, 0x08080000, IntPtr.Zero, directory, ref startup, out process));
            try
            {
                if (WaitForSingleObject(process.Process, 7000) != 0)
                {
                    TerminateProcess(process.Process, 1);
                    throw new TimeoutException("AppContainer worker timed out");
                }
                uint code;
                Require(GetExitCodeProcess(process.Process, out code));
                return code;
            }
            finally
            {
                CloseHandle(process.Thread);
                CloseHandle(process.Process);
            }
        }
        finally
        {
            if (initialized) DeleteProcThreadAttributeList(attributes);
            Marshal.FreeHGlobal(capabilities);
            Marshal.FreeHGlobal(attributes);
        }
    }

    private static void Require(bool succeeded)
    {
        if (!succeeded) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    }
}
