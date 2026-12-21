using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

namespace Mixtape.Core
{
    /// <summary>
    /// Réglage fin de la synchronisation des paroles (même logique que LyricsSync côté Mac) :
    /// décalage général (réglages), décalage mémorisé par titre (raccourcis clavier) et retard de la sortie audio.
    /// </summary>
    public static class LyricsSync
    {
        public const double Min = -1.5, Max = 1.5;

        /// <summary>Retard d'un casque Bluetooth (Windows ne donne pas la vraie valeur).</summary>
        public const double BluetoothDefault = 0.2;

        public static AudioOutput.Info Output { get; private set; }
        public static double TrackOffset { get; private set; }
        private static string _trackId = "";

        public static event Action Changed;

        public static double Latency => Settings.Current.LyricsAutoLatency && Output != null ? Output.Latency : 0;

        /// <summary>À ajouter à la position de Spotify pour allumer les mots au bon moment.</summary>
        public static double Shift => Settings.Current.LyricsOffset + TrackOffset - Latency;

        public static void SetTrack(string id)
        {
            _trackId = id ?? "";
            var map = Settings.Current.LyricsTrackOffsets;
            TrackOffset = map != null && map.TryGetValue(_trackId, out var v) ? v : 0;
            Changed?.Invoke();
        }

        public static void SetOffset(double value)
        {
            Settings.Current.LyricsOffset = Clamp(value);
            Settings.Current.Save();
            Changed?.Invoke();
        }

        public static void SetAutoLatency(bool on)
        {
            Settings.Current.LyricsAutoLatency = on;
            Settings.Current.Save();
            Changed?.Invoke();
        }

        /// <summary>Raccourci clavier : avance (+) ou recule (−) les paroles du titre en cours. Mémorisé.</summary>
        public static void Nudge(double delta)
        {
            if (_trackId.Length == 0) return;
            SetTrackOffset(TrackOffset + delta);
        }

        public static void ResetTrack() => SetTrackOffset(0);

        private static void SetTrackOffset(double value)
        {
            var s = Settings.Current;
            s.LyricsTrackOffsets ??= new Dictionary<string, double>();
            TrackOffset = Clamp(value);
            if (Math.Abs(TrackOffset) < 0.05)
            {
                TrackOffset = 0;
                s.LyricsTrackOffsets.Remove(_trackId);
            }
            else
            {
                s.LyricsTrackOffsets[_trackId] = TrackOffset;
                // on garde seulement les derniers réglages (quelques centaines de titres)
                if (s.LyricsTrackOffsets.Count > 400)
                {
                    var old = s.LyricsTrackOffsets.Keys.FirstOrDefault(k => k != _trackId);
                    if (old != null) s.LyricsTrackOffsets.Remove(old);
                }
            }
            s.Save();
            Changed?.Invoke();
        }

        /// <summary>Relit la sortie audio par défaut (en arrière-plan : appels COM).</summary>
        public static async Task RefreshOutputAsync()
        {
            var info = await Task.Run(() => AudioOutput.Current());
            bool changed = (info?.Name, info?.Latency) != (Output?.Name, Output?.Latency);
            Output = info;
            if (changed) Changed?.Invoke();
        }

        private static double Clamp(double v) => Math.Round(Math.Min(Max, Math.Max(Min, v)) * 10) / 10;

        /// <summary>« +0,3 s », « −0,2 s », « 0 s » (virgule ou point selon la langue)</summary>
        public static string Format(double v)
        {
            var r = Math.Round(v, 2);
            if (Math.Abs(r) < 0.005) return "0 s";
            return (r > 0 ? "+" : "−") + Math.Abs(r).ToString("0.0#", L.Culture) + " s";
        }
    }

    /// <summary>Sortie audio par défaut de Windows : nom et casque Bluetooth ou non.</summary>
    public static class AudioOutput
    {
        public sealed class Info
        {
            public string Name;
            public double Latency;
            public bool Wireless;
        }

        public static Info Current()
        {
            try
            {
                var enumerator = (IMMDeviceEnumerator)new MMDeviceEnumeratorCom();
                try
                {
                    // eRender = 0, eConsole = 0
                    if (enumerator.GetDefaultAudioEndpoint(0, 0, out var device) != 0 || device == null) return null;
                    try
                    {
                        if (device.OpenPropertyStore(0, out var store) != 0 || store == null) return null;
                        try
                        {
                            var name = ReadString(store, 14);        // PKEY_Device_FriendlyName
                            var bus = ReadString(store, 24);         // PKEY_Device_EnumeratorName : BTHENUM, BTHLEDEVICE, USB, HDAUDIO…
                            bool bluetooth = bus.IndexOf("BTH", StringComparison.OrdinalIgnoreCase) >= 0
                                || name.IndexOf("Bluetooth", StringComparison.OrdinalIgnoreCase) >= 0
                                || name.IndexOf("AirPods", StringComparison.OrdinalIgnoreCase) >= 0;
                            return new Info { Name = name, Wireless = bluetooth, Latency = bluetooth ? LyricsSync.BluetoothDefault : 0 };
                        }
                        finally { Marshal.ReleaseComObject(store); }
                    }
                    finally { Marshal.ReleaseComObject(device); }
                }
                finally { Marshal.ReleaseComObject(enumerator); }
            }
            catch { return null; }
        }

        private static readonly Guid DeviceProps = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0");

        private static string ReadString(IPropertyStore store, int pid)
        {
            var key = new PropertyKey { FormatId = DeviceProps, PropertyId = pid };
            if (store.GetValue(ref key, out var value) != 0) return "";
            try
            {
                const ushort VT_LPWSTR = 31;
                return value.Type == VT_LPWSTR && value.Pointer != IntPtr.Zero ? Marshal.PtrToStringUni(value.Pointer) ?? "" : "";
            }
            finally { PropVariantClear(ref value); }
        }

        // ── Interfaces COM de Windows (MMDevice API), juste ce qu'il faut ──

        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")]
        private class MMDeviceEnumeratorCom { }

        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IMMDeviceEnumerator
        {
            [PreserveSig] int EnumAudioEndpoints(int dataFlow, int stateMask, out IntPtr devices);
            [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
        }

        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IMMDevice
        {
            [PreserveSig] int Activate(ref Guid iid, int clsCtx, IntPtr activationParams, out IntPtr result);
            [PreserveSig] int OpenPropertyStore(int access, out IPropertyStore store);
        }

        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IPropertyStore
        {
            [PreserveSig] int GetCount(out int count);
            [PreserveSig] int GetAt(int index, out PropertyKey key);
            [PreserveSig] int GetValue(ref PropertyKey key, out PropVariant value);
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct PropertyKey
        {
            public Guid FormatId;
            public int PropertyId;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct PropVariant
        {
            public ushort Type;
            public ushort Reserved1, Reserved2, Reserved3;
            public IntPtr Pointer;
            public IntPtr Extra;
        }

        [DllImport("ole32.dll")]
        private static extern int PropVariantClear(ref PropVariant value);
    }
}
