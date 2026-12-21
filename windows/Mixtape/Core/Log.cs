using System;
using System.IO;

namespace Mixtape.Core
{
    /// <summary>
    /// Petit journal dans %APPDATA%\Mixtape\journal.txt : sert à comprendre un souci à distance
    /// (fond d'écran qui ne s'affiche pas, erreur imprévue). Rien de personnel n'y est écrit.
    /// </summary>
    public static class Log
    {
        private static readonly object Gate = new object();
        public static string FilePath => Path.Combine(Settings.Folder, "journal.txt");

        public static void Write(string message)
        {
            try
            {
                lock (Gate)
                {
                    Directory.CreateDirectory(Settings.Folder);
                    var file = new FileInfo(FilePath);
                    if (file.Exists && file.Length > 256 * 1024)
                    {
                        var old = FilePath + ".old";
                        if (File.Exists(old)) File.Delete(old);
                        File.Move(FilePath, old);
                    }
                    File.AppendAllText(FilePath, $"{DateTime.Now:yyyy-MM-dd HH:mm:ss}  {message}{Environment.NewLine}");
                }
            }
            catch { }
        }

        public static void Error(string where, Exception e) => Write($"ERREUR {where} : {e}");
    }
}
