using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>« Ta rétro » : la carte à partager (1080 × 1920) d'une semaine, d'un mois ou d'une année. Même dessin que sur Mac.</summary>
    public static class RetroCard
    {
        public static BitmapSource Render(Retro retro, int days, string dates, ArtworkResult art)
        {
            const int W = ShareMoment.Width, H = ShareMoment.Height;
            var colors = art?.Colors != null && art.Colors.Length > 0 ? art.Colors : ArtworkService.DefaultColors;
            Color accent = colors[0], second = colors.Length > 1 ? colors[1] : colors[0];
            var root = new Grid { Width = W, Height = H, Background = Brushes.Black, ClipToBounds = true };

            // Fond : pochette floue assombrie, ou dégradé
            if (art?.Blurred != null)
            {
                root.Children.Add(new Image
                {
                    Source = art.Blurred,
                    Stretch = Stretch.UniformToFill,
                    Width = W * 1.2,
                    Height = H * 1.2,
                    Margin = new Thickness(-W * 0.1, -H * 0.1, -W * 0.1, -H * 0.1),
                    Effect = new BlurEffect { Radius = 70, KernelType = KernelType.Gaussian },
                });
                root.Children.Add(new Border { Background = Gradient(new Point(0, 0), new Point(0, 1), Alpha(Colors.Black, 0.55), Alpha(Colors.Black, 0.8)) });
            }
            else root.Children.Add(new Border { Background = Gradient(new Point(0, 0), new Point(1, 1), Alpha(accent, 0.45), Colors.Black, Alpha(second, 0.25)) });

            var page = new DockPanel { Margin = new Thickness(78, 130, 78, 90), LastChildFill = false };
            root.Children.Add(page);
            void Top(UIElement el) { DockPanel.SetDock(el, Dock.Top); page.Children.Add(el); }
            void Bottom(UIElement el) { DockPanel.SetDock(el, Dock.Bottom); page.Children.Add(el); }

            var title = Ui.Text(Retro.Title(days), 132, FontWeights.Black, Gradient(new Point(0, 0), new Point(1, 0), accent, second), Ui.Condensed);
            Top(Fit(title, W - 156, HorizontalAlignment.Left));
            Top(Ui.Text(dates, 36, FontWeights.SemiBold, Ui.White(0.6)));

            // Pochette du titre n° 1 et grands nombres
            var cover = new Border
            {
                Width = 440,
                Height = 440,
                CornerRadius = new CornerRadius(36),
                Background = art?.Sharp != null ? new ImageBrush(art.Sharp) { Stretch = Stretch.UniformToFill } : (Brush)Gradient(new Point(0, 0), new Point(1, 1), accent, second),
                Effect = new DropShadowEffect { Color = accent, BlurRadius = 100, ShadowDepth = 0, Opacity = 0.5 },
            };
            if (art?.Sharp == null) cover.Child = Ui.Icon("\uE8D6", 150, Ui.White(0.85));
            var numbers = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(44, 0, 0, 0) };
            numbers.Children.Add(Number(retro.Minutes, L.T("minutes"), 124));
            numbers.Children.Add(Number(retro.SongCount, L.T("titres"), 66));
            numbers.Children.Add(Number(retro.ArtistCount, L.T("artistes"), 66));
            var hero = new Grid { Margin = new Thickness(0, 56, 0, 0) };
            hero.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            hero.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            hero.Children.Add(cover);
            Grid.SetColumn(numbers, 1);
            hero.Children.Add(numbers);
            Top(hero);

            var lists = new Grid { Margin = new Thickness(0, 70, 0, 0) };
            lists.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            lists.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(44) });
            lists.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            lists.Children.Add(Column(L.T("Mes artistes"), accent, retro.Artists.Select(a => (a.Name, Math.Max(1, a.Minutes) + " min"))));
            var songs = Column(L.T("Mes titres"), accent, retro.Songs.Select(s => (s.Title, s.Artist)));
            Grid.SetColumn(songs, 2);
            lists.Children.Add(songs);
            Top(lists);

            // De bas en haut : signature, heures, phrase
            var brand = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 54, 0, 0) };
            brand.Children.Add(Ui.Icon("\uEC4F", 28, Ui.White(0.45)));
            var name = Ui.Text("Mixtape", 30, FontWeights.Heavy, Ui.White(0.45));
            name.Margin = new Thickness(10, 0, 0, 0);
            brand.Children.Add(name);
            Bottom(brand);
            var marks = new Grid { Margin = new Thickness(0, 14, 0, 0) };
            for (int i = 0; i < 4; i++)
            {
                marks.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                var mark = Ui.Text(i * 6 + " h", 24, FontWeights.Medium, Ui.White(0.45));
                Grid.SetColumn(mark, i);
                marks.Children.Add(mark);
            }
            Bottom(marks);
            var bars = new Grid { Height = 140 };
            double max = Math.Max(0.01, retro.Hours.Max());
            int moment = retro.Moment;
            for (int h = 0; h < 24; h++)
            {
                bars.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                var bar = new Border
                {
                    Height = 10 + 130 * retro.Hours[h] / max,
                    CornerRadius = new CornerRadius(5),
                    Margin = new Thickness(4, 0, 4, 0),
                    VerticalAlignment = VerticalAlignment.Bottom,
                    Background = Retro.Slot(h) == moment ? Ui.Solid(accent) : Ui.White(0.28),
                };
                Grid.SetColumn(bar, h);
                bars.Children.Add(bar);
            }
            Bottom(bars);
            var phrase = Ui.Text(retro.MomentText, 34, FontWeights.Heavy);
            phrase.Margin = new Thickness(0, 0, 0, 18);
            Bottom(phrase);

            root.Measure(new Size(W, H));
            root.Arrange(new Rect(0, 0, W, H));
            root.UpdateLayout();
            var bmp = new RenderTargetBitmap(W, H, 96, 96, PixelFormats.Pbgra32);
            bmp.Render(root);
            bmp.Freeze();
            return bmp;
        }

        private static Color Alpha(Color c, double a) => Color.FromArgb((byte)(255 * a), c.R, c.G, c.B);

        private static LinearGradientBrush Gradient(Point from, Point to, params Color[] colors)
        {
            var g = new LinearGradientBrush { StartPoint = from, EndPoint = to };
            for (int i = 0; i < colors.Length; i++) g.GradientStops.Add(new GradientStop(colors[i], colors.Length == 1 ? 0 : (double)i / (colors.Length - 1)));
            return g;
        }

        /// <summary>Trop large : le texte rétrécit au lieu d'être coupé.</summary>
        private static Viewbox Fit(TextBlock text, double width, HorizontalAlignment side) => new Viewbox
        {
            Child = text,
            MaxWidth = width,
            Stretch = Stretch.Uniform,
            StretchDirection = StretchDirection.DownOnly,
            HorizontalAlignment = side,
        };

        private static StackPanel Number(int value, string label, double size)
        {
            var box = new StackPanel { Margin = new Thickness(0, 0, 0, 20) };
            box.Children.Add(Fit(Ui.Text(value.ToString("N0", L.Culture), size, FontWeights.Black, null, Ui.Condensed), 430, HorizontalAlignment.Left));
            box.Children.Add(Ui.Text(label, 32, FontWeights.SemiBold, Ui.White(0.6)));
            return box;
        }

        private static StackPanel Column(string title, Color accent, IEnumerable<(string Main, string Sub)> items)
        {
            var box = new StackPanel();
            var head = Ui.Text(title, 34, FontWeights.Heavy, Ui.Solid(accent));
            head.Margin = new Thickness(0, 0, 0, 22);
            box.Children.Add(head);
            int rank = 0;
            foreach (var (main, sub) in items)
            {
                var row = new Grid { Height = 92 };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(44) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.Children.Add(Ui.Text((++rank).ToString(), 36, FontWeights.Black, Ui.White(0.45), Ui.Condensed));
                var texts = new StackPanel();
                texts.Children.Add(Ui.Text(main, 36, FontWeights.Bold));
                if (sub != null) texts.Children.Add(Ui.Text(sub, 26, FontWeights.Medium, Ui.White(0.55)));
                Grid.SetColumn(texts, 1);
                row.Children.Add(texts);
                box.Children.Add(row);
            }
            return box;
        }
    }

    /// <summary>La fenêtre « Ta rétro » : la carte à gauche, la période, le partage et les réglages à droite.</summary>
    public sealed class RetroWindow : Window
    {
        private readonly AppHost _host;
        private readonly Border _card = new Border { Width = 346, Height = 614, CornerRadius = new CornerRadius(18), BorderBrush = Ui.White(0.14), BorderThickness = new Thickness(1) };
        private readonly StackPanel _periods = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 14, 0, 18) };
        private readonly Border _share;
        private int _days = 7;
        private int _loading;          // une période choisie entre-temps annule l'ancienne
        private BitmapSource _image;
        private string _artFor;
        private ArtworkResult _art;

        public RetroWindow(AppHost host)
        {
            _host = host;
            Title = L.T("Ta rétro") + " — Mixtape";
            ResizeMode = ResizeMode.NoResize;
            SizeToContent = SizeToContent.WidthAndHeight;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = Ui.Solid(Color.FromRgb(15, 15, 17));

            // écran de portable agrandi (150 %) : la carte rapetisse, la fenêtre reste entière
            _card.Height = Math.Min(614, Math.Max(380, ScreenPlace.MouseArea.Height - 110));
            _card.Width = _card.Height * ShareMoment.Width / ShareMoment.Height;

            var side = new DockPanel { Width = 280, Margin = new Thickness(28, 0, 0, 0), LastChildFill = false };
            void Top(UIElement el) { DockPanel.SetDock(el, Dock.Top); side.Children.Add(el); }
            void Bottom(UIElement el) { DockPanel.SetDock(el, Dock.Bottom); side.Children.Add(el); }
            Top(Ui.Text(L.T("Ta rétro"), 36, FontWeights.Black, null, Ui.Condensed));
            Top(_periods);
            _share = Ui.Pill(L.T("Partager ma rétro"), Share, true, "\uE72D");
            _share.HorizontalAlignment = HorizontalAlignment.Left;
            Top(_share);

            var erase = Ui.Pill(L.T("Effacer mon historique"), Erase, false, "\uE74D");
            erase.HorizontalAlignment = HorizontalAlignment.Left;
            Bottom(erase);
            var note = Ui.Text(L.T("Tout reste sur cet ordinateur, rien n'est envoyé. Une vidéo du navigateur ne compte que si c'est une chanson connue."), 11, FontWeights.Normal, Ui.White(0.55));
            note.TextWrapping = TextWrapping.Wrap;
            note.TextTrimming = TextTrimming.None;
            note.Margin = new Thickness(4, 6, 0, 14);
            Bottom(note);
            Bottom(Ui.Switch(L.T("Compter mes écoutes"), () => Settings.Current.RetroEnabled, v =>
            {
                Settings.Current.RetroEnabled = v;
                Settings.Current.Save();
                _host.Listening.Save();
            }));

            var root = new DockPanel { Margin = new Thickness(28) };
            DockPanel.SetDock(_card, Dock.Left);
            root.Children.Add(_card);
            root.Children.Add(side);
            Content = root;
            Closed += (s, e) => _loading++;   // fermée pendant le chargement : rien à dessiner
            KeyDown += (s, e) => { if (e.Key == System.Windows.Input.Key.Escape) Close(); };
            Show(7);
        }

        private void Show(int days)
        {
            _days = days;
            _periods.Children.Clear();
            foreach (var p in Retro.Periods)
            {
                bool on = p == days;
                var b = Ui.Clickable(Ui.Text(Retro.Label(p), 12, FontWeights.SemiBold, on ? Ui.Black() : Ui.White()), () => Show(p), 14,
                    on ? Ui.White() : Ui.White(0.1), on ? Ui.White(0.85) : Ui.White(0.18), new Thickness(12, 7, 12, 7));
                b.Margin = new Thickness(0, 0, 6, 0);
                _periods.Children.Add(b);
            }
            _ = LoadAsync(++_loading);
        }

        private async Task LoadAsync(int ticket)
        {
            try
            {
                Ready(null);
                int days = _days;
                var retro = await _host.Listening.RetroAsync(days);
                if (ticket != _loading) return;
                if (retro.IsEmpty)
                {
                    var empty = Ui.Text(L.T("Rien pour l'instant. Écoute quelques titres et reviens : ta rétro se remplit toute seule."), 14, FontWeights.Medium, Ui.White(0.6));
                    empty.TextWrapping = TextWrapping.Wrap;
                    empty.TextTrimming = TextTrimming.None;
                    empty.TextAlignment = TextAlignment.Center;
                    empty.VerticalAlignment = VerticalAlignment.Center;
                    empty.Margin = new Thickness(34);
                    _card.Background = Ui.White(0.05);
                    _card.Child = empty;
                    return;
                }
                var best = retro.Songs[0];
                var key = best.Artist + "\n" + best.Title;
                var dates = Dates(days);
                Ready(RetroCard.Render(retro, days, dates, _artFor == key ? _art : null));
                if (_artFor == key) return;

                // la pochette du titre n° 1 arrive ensuite
                var data = await ArtworkService.DownloadHdAsync(best.Artist, best.Album, best.Title);
                var art = data == null ? null : await Task.Run(() => ArtworkService.Process(data));
                if (ticket != _loading || art == null) return;
                _artFor = key;
                _art = art;
                Ready(RetroCard.Render(retro, days, dates, art));
            }
            catch (Exception e) { Log.Error("rétro", e); }
        }

        /// <summary>L'image est prête (null : rien à partager pour l'instant).</summary>
        private void Ready(BitmapSource image)
        {
            _image = image;
            _share.IsEnabled = image != null;
            _share.Opacity = image != null ? 1 : 0.4;
            if (image == null) return;
            _card.Child = null;
            _card.Background = new ImageBrush(image) { Stretch = Stretch.UniformToFill };
            RenderOptions.SetBitmapScalingMode(_card, BitmapScalingMode.HighQuality);
        }

        private static string Dates(int days)
        {
            var c = L.Culture;
            var format = days > 100 ? "MMM yyyy" : "d MMM";
            return DateTime.Now.AddDays(1 - days).ToString(format, c) + " – " + DateTime.Now.ToString(format, c);
        }

        private void Share()
        {
            if (_image != null) _host.PublishImage(_image, ShareFile.Name(Retro.Title(_days), null, DateTime.Now), L.T("Ta rétro"));
        }

        private void Erase()
        {
            var answer = MessageBox.Show(this, L.T("Effacer tout ton historique d'écoute ? On ne pourra pas le récupérer."),
                "Mixtape", MessageBoxButton.YesNo, MessageBoxImage.Warning, MessageBoxResult.No);
            if (answer != MessageBoxResult.Yes) return;
            _host.Listening.Erase();
            Show(_days);
        }
    }
}
