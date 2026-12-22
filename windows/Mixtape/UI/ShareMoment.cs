using System;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>
    /// « Partager ce moment » : image verticale 1080 × 1920 (story Instagram / TikTok) de l'instant.
    /// Pochette floue en fond, pochette nette, ligne de paroles en cours (mot chanté en couleur), titre, artiste.
    /// </summary>
    public static class ShareMoment
    {
        public const int Width = 1080, Height = 1920;

        /// <summary>Ce que l'image montre.</summary>
        public sealed class Moment
        {
            public string Title = "";
            public string Artist = "";
            public string Line;
            public int Lit;
            public Color Accent = Colors.White;
            public BitmapSource Sharp;
            public BitmapSource Blurred;
        }

        public static Moment Capture(NowPlaying np)
        {
            var t = np.Media.Track;
            if (t == null) return null;
            var m = new Moment
            {
                Title = t.Title ?? "",
                Artist = t.Artist ?? "",
                Accent = Themes.Current(np.SceneColors)[0],
                Sharp = np.Art?.Sharp,
                Blurred = np.Art?.Blurred,
            };
            var lyrics = np.Lyrics;
            if (lyrics?.Kind == LyricsKind.Synced && lyrics.Lines?.Count > 0)
            {
                var f = LyricsFrame.Make(lyrics.Lines, np.LyricsPosition);
                if (f.Index >= 0 && f.Current != "♪") { m.Line = f.Current; m.Lit = f.Lit; }
            }
            return m;
        }

        /// <summary>Dessine l'image (sur le fil de l'interface).</summary>
        public static BitmapSource Render(Moment m)
        {
            var root = new Grid { Width = Width, Height = Height, Background = Brushes.Black, ClipToBounds = true };

            // Fond : pochette floue (ou dégradé de la couleur d'accent)
            var bg = m.Blurred ?? m.Sharp;
            if (bg != null)
            {
                root.Children.Add(new Image
                {
                    Source = bg,
                    Stretch = Stretch.UniformToFill,
                    Width = Width * 1.15,
                    Height = Height * 1.15,
                    HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center,
                    Margin = new Thickness(-Width * 0.075, -Height * 0.075, -Width * 0.075, -Height * 0.075),
                    Effect = new BlurEffect { Radius = m.Blurred == null ? 120 : 50, KernelType = KernelType.Gaussian },
                });
            }
            else
            {
                root.Background = new LinearGradientBrush(Color.FromArgb(220, m.Accent.R, m.Accent.G, m.Accent.B), Colors.Black, 45);
            }
            var shade = new LinearGradientBrush { StartPoint = new Point(0, 0), EndPoint = new Point(0, 1) };
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(64, 0, 0, 0), 0));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(38, 0, 0, 0), 0.45));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(170, 0, 0, 0), 1));
            root.Children.Add(new Border { Background = shade });

            var stack = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(70, 0, 70, 0) };

            // Pochette nette
            var cover = new Border
            {
                Width = 700,
                Height = 700,
                CornerRadius = new CornerRadius(44),
                HorizontalAlignment = HorizontalAlignment.Center,
                Background = m.Sharp != null ? new ImageBrush(m.Sharp) { Stretch = Stretch.UniformToFill } : (Brush)Ui.White(0.1),
                Effect = new DropShadowEffect { Color = m.Accent, BlurRadius = 120, ShadowDepth = 10, Direction = 270, Opacity = 0.6 },
            };
            if (m.Sharp == null) cover.Child = Ui.Icon("\uE8D6", 200, Ui.White(0.4));
            stack.Children.Add(cover);

            // Ligne de paroles en cours : les mots déjà chantés dans la couleur d'accent
            if (!string.IsNullOrEmpty(m.Line))
            {
                var line = new TextBlock
                {
                    FontFamily = Ui.Condensed,
                    FontWeight = FontWeights.Black,
                    FontSize = FitSize(m.Line),
                    TextAlignment = TextAlignment.Center,
                    TextWrapping = TextWrapping.Wrap,
                    MaxWidth = 940,
                    Margin = new Thickness(0, 90, 0, 0),
                    HorizontalAlignment = HorizontalAlignment.Center,
                    Effect = new DropShadowEffect { Color = Colors.Black, BlurRadius = 24, ShadowDepth = 4, Direction = 270, Opacity = 0.5 },
                };
                var words = m.Line.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                var on = Ui.Solid(m.Accent);
                for (int i = 0; i < words.Length; i++)
                    line.Inlines.Add(new Run(i < words.Length - 1 ? words[i] + " " : words[i]) { Foreground = i < m.Lit ? on : Ui.White() });
                stack.Children.Add(line);
            }

            var title = Ui.Text(m.Title, 50, FontWeights.Bold);
            title.TextAlignment = TextAlignment.Center;
            title.TextWrapping = TextWrapping.Wrap;
            title.MaxHeight = 140;
            title.TextTrimming = TextTrimming.CharacterEllipsis;
            title.HorizontalAlignment = HorizontalAlignment.Center;
            title.Margin = new Thickness(0, 80, 0, 10);
            stack.Children.Add(title);
            var artist = Ui.Text(m.Artist, 36, FontWeights.Medium, Ui.White(0.7));
            artist.TextAlignment = TextAlignment.Center;
            artist.TextTrimming = TextTrimming.CharacterEllipsis;
            artist.HorizontalAlignment = HorizontalAlignment.Center;
            stack.Children.Add(artist);
            root.Children.Add(stack);

            // Petite signature, discrète
            var brand = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 90) };
            brand.Children.Add(Ui.Icon("\uEC4F", 28, Ui.White(0.45)));
            var name = Ui.Text("Mixtape", 30, FontWeights.Heavy, Ui.White(0.45));
            name.Margin = new Thickness(10, 0, 0, 0);
            brand.Children.Add(name);
            root.Children.Add(brand);

            root.Measure(new Size(Width, Height));
            root.Arrange(new Rect(0, 0, Width, Height));
            root.UpdateLayout();
            var bmp = new RenderTargetBitmap(Width, Height, 96, 96, PixelFormats.Pbgra32);
            bmp.Render(root);
            bmp.Freeze();
            return bmp;
        }

        /// <summary>Lignes longues : un peu plus petit pour tenir en 4 lignes.</summary>
        public static double FitSize(string line)
        {
            int n = line?.Length ?? 0;
            return n <= 30 ? 92 : n <= 60 ? 78 : n <= 100 ? 64 : 52;
        }

        /// <summary>Enregistre dans Images\Mixtape (ou le Bureau, ou le dossier temporaire). Renvoie le fichier, ou null.</summary>
        public static string Save(BitmapSource image, string fileName)
        {
            var folders = new[]
            {
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures), "Mixtape"),
                Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory),
                Path.GetTempPath(),
            };
            foreach (var folder in folders)
            {
                if (string.IsNullOrEmpty(folder)) continue;
                try
                {
                    Directory.CreateDirectory(folder);
                    var path = Path.Combine(folder, fileName);
                    var enc = new PngBitmapEncoder();
                    enc.Frames.Add(BitmapFrame.Create(image));
                    using (var fs = File.Create(path)) enc.Save(fs);
                    return path;
                }
                catch (Exception e) { Log.Error("partage : enregistrement", e); }
            }
            return null;
        }

        /// <summary>Copie l'image (le presse-papiers peut être occupé par une autre app : on réessaie).</summary>
        public static bool Copy(BitmapSource image)
        {
            for (int i = 0; i < 3; i++)
            {
                try { Clipboard.SetImage(image); return true; }
                catch { System.Threading.Thread.Sleep(80); }
            }
            return false;
        }
    }
}
