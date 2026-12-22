using System;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using Mixtape.Core;
using Mixtape.UI;
using Forms = System.Windows.Forms;

namespace Mixtape
{
    public static class Program
    {
        // Nom gardé des anciennes versions : relancer pendant une mise à jour marche encore
        public const string SecondLaunchSignal = "Mixtape.ShowSettings";

        [DllImport("user32.dll")]
        private static extern bool AllowSetForegroundWindow(int processId);

        [STAThread]
        public static int Main(string[] args)
        {
            // Windows lance l'économiseur avec /s (plein écran), /p (aperçu) ou /c (réglages)
            var mode = args.Length > 0 ? args[0].Trim().ToLowerInvariant() : "";

            if (mode.StartsWith("/p")) return 0;   // petit aperçu : rien à dessiner

            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            // Filet de sécurité : une erreur imprévue (réseau, presse-papiers, méthode « async void »…)
            // ne doit pas fermer le fond d'écran
            app.DispatcherUnhandledException += (s, e) =>
            {
                Log.Error("interface", e.Exception);
                e.Handled = true;
            };
            AppDomain.CurrentDomain.UnhandledException += (s, e) => Log.Error("app", e.ExceptionObject as Exception ?? new Exception("?"));
            System.Threading.Tasks.TaskScheduler.UnobservedTaskException += (s, e) => { Log.Error("tâche", e.Exception); e.SetObserved(); };
            Mixtape.UI.Perf.Init();

            if (mode.StartsWith("/s"))
            {
                app.Startup += async (s, e) =>
                {
                    var np = new NowPlaying();
                    await np.StartAsync();
                    foreach (var screen in Forms.Screen.AllScreens)
                        new SaverWindow(np, screen, screen.Primary).Show();
                };
                app.Run();
                return 0;
            }

            if (mode.StartsWith("/c"))
            {
                MessageBox.Show(L.T("Les réglages se trouvent dans l'app Mixtape : clique sur son icône près de l'horloge de Windows."),
                    "Mixtape", MessageBoxButton.OK, MessageBoxImage.Information);
                return 0;
            }

            // Une seule copie de l'app à la fois (on attend un peu en cas de redémarrage)
            var mutex = new Mutex(true, "Mixtape.SingleInstance", out bool created);
            if (!created && args.Contains("--restart"))
            {
                try { created = mutex.WaitOne(TimeSpan.FromSeconds(5)); } catch (AbandonedMutexException) { created = true; }
            }
            if (!created)
            {
                // Mixtape tourne déjà : on lui demande d'ouvrir son mini-lecteur au lieu de ne rien faire
                try
                {
                    AllowSetForegroundWindow(-1);   // -1 : l'autre Mixtape a le droit de passer devant
                    using var show = EventWaitHandle.OpenExisting(SecondLaunchSignal);
                    show.Set();
                }
                catch { }
                return 0;
            }
            Log.Write($"Démarrage Mixtape {typeof(Program).Assembly.GetName().Version} sur Windows {Environment.OSVersion.Version}, niveau graphique {System.Windows.Media.RenderCapability.Tier >> 16}");

            var host = new AppHost();
            app.Startup += (s, e) => host.Start();
            app.Exit += (s, e) => host.Listening.Save();   // Windows s'éteint : la dernière minute compte aussi
            app.Run();
            GC.KeepAlive(mutex);
            return 0;
        }
    }
}
