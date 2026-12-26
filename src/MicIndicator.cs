using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

static class AudioGuids
{
    public const string DeviceEnumeratorInterface = "A95664D2-9614-4F35-A746-DE8DB63617E6"; // IMMDeviceEnumerator
    public const string DeviceInterface = "D666063F-1587-4E43-81F1-B948E807363F"; // IMMDevice
    public const string PropertyStoreInterface = "886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"; // IPropertyStore
    public const string EndpointVolumeInterface = "5CDF2C82-841E-4546-9722-0CF74078229A"; // IAudioEndpointVolume
    public const string DeviceFriendlyNamePropertyFormat = "A45C254E-DF1C-4EFD-8020-67D146A850E0"; // PKEY_Device_FriendlyName format ID
    public const string DeviceEnumeratorClass = "BCDE0395-E52F-467C-8E3D-C4579291692E"; // MMDeviceEnumerator class
}

[ComImport, Guid(AudioGuids.DeviceEnumeratorInterface), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IDeviceEnumerator
{
    [PreserveSig] int EnumAudioEndpoints(int flow, int mask, out IntPtr collection);
    [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IDevice device);
}
[ComImport, Guid(AudioGuids.DeviceInterface), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IDevice
{
    [PreserveSig] int Activate(ref Guid interfaceId, int context, IntPtr parameters, [MarshalAs(UnmanagedType.IUnknown)] out object result);
    [PreserveSig] int OpenPropertyStore(int access, out IPropertyStore store);
    [PreserveSig] int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
}
[StructLayout(LayoutKind.Sequential)] struct PropertyKey { public Guid format; public uint id; }
[StructLayout(LayoutKind.Explicit, Size = 24)] struct PropVariant { [FieldOffset(0)] public ushort type; [FieldOffset(8)] public IntPtr pointer; }
[ComImport, Guid(AudioGuids.PropertyStoreInterface), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IPropertyStore { [PreserveSig] int GetCount(out uint count); [PreserveSig] int GetAt(uint index, out PropertyKey key); [PreserveSig] int GetValue(ref PropertyKey key, out PropVariant value); }
[ComImport, Guid(AudioGuids.EndpointVolumeInterface), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IVolume
{
    // Unused COM vtable slots must stay in this order before GetMute.
    void UnusedRegisterControlChangeNotify();
    void UnusedUnregisterControlChangeNotify();
    void UnusedGetChannelCount();
    void UnusedSetMasterVolumeLevel();
    void UnusedSetMasterVolumeLevelScalar();
    void UnusedGetMasterVolumeLevel();
    void UnusedGetMasterVolumeLevelScalar();
    void UnusedSetChannelVolumeLevel();
    void UnusedSetChannelVolumeLevelScalar();
    void UnusedGetChannelVolumeLevel();
    void UnusedGetChannelVolumeLevelScalar();
    void UnusedSetMute();
    [PreserveSig] int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
}

enum TrayUpdate { None, Refresh, MicrophoneChanged }

sealed class MicrophoneTracker
{
    int previousMuteState = -2;
    string previousName;
    string lastEndpointId;

    public TrayUpdate Observe(int muteState, string name, string endpointId)
    {
        // Keep the last usable identity across disconnects and audio service restarts.
        bool switched = false;
        if (muteState >= 0 && !string.IsNullOrEmpty(endpointId))
        {
            switched = lastEndpointId != null && lastEndpointId != endpointId;
            lastEndpointId = endpointId;
        }
        if (!switched && muteState == previousMuteState && name == previousName) return TrayUpdate.None;
        previousMuteState = muteState;
        previousName = name;
        return switched ? TrayUpdate.MicrophoneChanged : TrayUpdate.Refresh;
    }
}

public static class MicIndicator
{
    [DllImport("user32.dll")] static extern bool DestroyIcon(IntPtr icon);
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PropVariant value);
    static string ReadDeviceName(IDevice device)
    {
        IPropertyStore store = null;
        PropVariant value = new PropVariant();
        try
        {
            Marshal.ThrowExceptionForHR(device.OpenPropertyStore(0, out store));
            PropertyKey friendlyNameKey = new PropertyKey { format = new Guid(AudioGuids.DeviceFriendlyNamePropertyFormat), id = 14 };
            Marshal.ThrowExceptionForHR(store.GetValue(ref friendlyNameKey, out value));
            return value.type == 31 ? Marshal.PtrToStringUni(value.pointer) : null;
        }
        catch
        {
            return null;
        }
        finally
        {
            PropVariantClear(ref value);
            if (store != null) Marshal.ReleaseComObject(store);
        }
    }
    static int ReadDefaultMuteState(out string deviceName, out string endpointId)
    {
        deviceName = null;
        endpointId = null;
        object enumerator = null, endpointVolume = null; IDevice device = null;
        try
        {
            enumerator = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid(AudioGuids.DeviceEnumeratorClass)));
            Marshal.ThrowExceptionForHR(((IDeviceEnumerator)enumerator).GetDefaultAudioEndpoint(1, 1, out device));
            // IMMDevice::GetId returns a CoTaskMem string owned by the LPWStr marshaler.
            // A failed identity lookup should still allow mute and name updates.
            if (device.GetId(out endpointId) < 0) endpointId = null;
            Guid interfaceId = new Guid(AudioGuids.EndpointVolumeInterface);
            deviceName = ReadDeviceName(device);
            Marshal.ThrowExceptionForHR(device.Activate(ref interfaceId, 23, IntPtr.Zero, out endpointVolume));
            bool muted; Marshal.ThrowExceptionForHR(((IVolume)endpointVolume).GetMute(out muted));
            return muted ? 1 : 0;
        }
        catch { return -1; }
        finally
        {
            if (endpointVolume != null) Marshal.ReleaseComObject(endpointVolume);
            if (device != null) Marshal.ReleaseComObject(device);
            if (enumerator != null) Marshal.ReleaseComObject(enumerator);
        }
    }
    static Icon MakeIcon(int state)
    {
        using (Bitmap bitmap = new Bitmap(32, 32))
        using (Graphics g = Graphics.FromImage(bitmap))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            Color color = state < 0 ? Color.Gray : (state == 1 ? Color.Firebrick : Color.ForestGreen);
            using (Brush background = new SolidBrush(color)) g.FillEllipse(background, 1, 1, 30, 30);
            if (state < 0)
            {
                using (Font font = new Font("Arial", 16, FontStyle.Bold)) g.DrawString("?", font, Brushes.White, 7, 3);
            }
            else
            {
                g.FillEllipse(Brushes.White, 12, 6, 8, 14);
                using (Pen pen = new Pen(Color.White, 2.5f))
                {
                    g.DrawArc(pen, 9, 11, 14, 12, 0, 180);
                    g.DrawLine(pen, 16, 23, 16, 26); g.DrawLine(pen, 12, 26, 20, 26);
                }
                if (state == 1)
                {
                    using (Pen dark = new Pen(Color.Firebrick, 5)) g.DrawLine(dark, 7, 7, 25, 25);
                    using (Pen slash = new Pen(Color.White, 2)) g.DrawLine(slash, 7, 7, 25, 25);
                }
            }
            IntPtr handle = bitmap.GetHicon();
            Icon icon = (Icon)Icon.FromHandle(handle).Clone(); DestroyIcon(handle);
            return icon;
        }
    }
    static void ReadResources(string directory, string file, System.Collections.Generic.Dictionary<string, string> strings)
    {
        // The portable executable reads only its signed manifest resources.
        Stream stream;
        if (directory == null)
        {
            stream = typeof(MicIndicator).Assembly.GetManifestResourceStream(file);
        }
        else
        {
            string path = Path.Combine(directory, file);
            stream = File.Exists(path) ? File.OpenRead(path) : null;
        }
        if (stream == null)
        {
            if (file == "Strings.resx") throw new FileNotFoundException("Missing default language", file);
            return;
        }
        using (stream)
        using (var reader = new System.Resources.ResXResourceReader(stream))
        {
            foreach (System.Collections.DictionaryEntry entry in reader)
            {
                strings[(string)entry.Key] = (string)entry.Value;
            }
        }
    }
    static System.Collections.Generic.Dictionary<string, string> LoadStrings(string directory, System.Globalization.CultureInfo culture)
    {
        var strings = new System.Collections.Generic.Dictionary<string, string>();
        ReadResources(directory, "Strings.resx", strings);
        string language = culture.TwoLetterISOLanguageName;
        if (language == "zh")
        {
            string name = culture.Name;
            bool traditional = name.StartsWith("zh-Hant", StringComparison.OrdinalIgnoreCase) || name.Equals("zh-TW", StringComparison.OrdinalIgnoreCase) || name.Equals("zh-HK", StringComparison.OrdinalIgnoreCase) || name.Equals("zh-MO", StringComparison.OrdinalIgnoreCase);
            language = traditional ? "zh-Hant" : "zh-Hans";
        }
        ReadResources(directory, "Strings." + language + ".resx", strings);
        return strings;
    }
    [STAThread]
    public static int Main(string[] args)
    {
        return Run(null, args.Length == 1 && args[0] == "--smoke-test");
    }

    public static int Run(string resourceDirectory, bool smokeTest = false)
    {
        // Keep the handle alive for the whole message loop, across both editions.
        bool first;
        using (var instance = new System.Threading.Mutex(false, @"Local\MicMuteIndicator.Tray", out first))
        {
            // A skipped smoke test must not be reported as successful.
            if (!first) return smokeTest ? 2 : 0;
            RunTray(resourceDirectory, smokeTest);
            return 0;
        }
    }

    static void RunTray(string resourceDirectory, bool smokeTest)
    {
        var culture = System.Globalization.CultureInfo.CurrentUICulture;
        var strings = LoadStrings(resourceDirectory, culture);

        Icon[] icons = { MakeIcon(0), MakeIcon(1), MakeIcon(-1) };
        ContextMenuStrip menu = new ContextMenuStrip();
        if (culture.TwoLetterISOLanguageName == "ar") menu.RightToLeft = RightToLeft.Yes;
        ToolStripMenuItem status = new ToolStripMenuItem(strings["Checking"]);
        status.Enabled = false; menu.Items.Add(status);
        menu.Items.Add(strings["SoundSettings"], null, (s, e) => System.Diagnostics.Process.Start("ms-settings:sound"));
        menu.Items.Add(strings["Exit"], null, (s, e) => Application.ExitThread());
        NotifyIcon tray = new NotifyIcon();
        tray.Icon = icons[2]; tray.Text = strings["Checking"];
        tray.ContextMenuStrip = menu; tray.Visible = true;
        var tracker = new MicrophoneTracker();
        Action update = () =>
        {
            string deviceName, endpointId;
            int muteState = ReadDefaultMuteState(out deviceName, out endpointId);
            TrayUpdate change = tracker.Observe(muteState, deviceName, endpointId);
            if (change == TrayUpdate.None) return;
            tray.Icon = icons[muteState < 0 ? 2 : muteState];
            string description = muteState < 0 ? strings["Unavailable"] : string.Format(muteState == 1 ? strings["Muted"] : strings["Unmuted"], string.IsNullOrEmpty(deviceName) ? strings["UnknownMicrophone"] : deviceName);
            status.Text = description;
            tray.Text = description.Length > 63 ? description.Substring(0, 60) + "..." : description;
            if (change == TrayUpdate.MicrophoneChanged && !smokeTest)
            {
                tray.ShowBalloonTip(3000, strings["MicrophoneChanged"], description, ToolTipIcon.Info);
            }
        };
        System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
        timer.Interval = 1000;
        timer.Tick += (s, e) =>
        {
            update();
            if (smokeTest) Application.ExitThread();
        };
        update(); timer.Start(); Application.Run();
        timer.Stop(); tray.Visible = false; tray.Dispose(); menu.Dispose(); timer.Dispose();
        foreach (Icon icon in icons) icon.Dispose();
    }
}
