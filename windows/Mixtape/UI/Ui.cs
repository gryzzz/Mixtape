using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;

namespace Mixtape.UI
{
    /// <summary>Petits éléments d'interface réutilisables (sans XAML).</summary>
    public static class Ui
    {
        public static readonly FontFamily Condensed = new FontFamily("Bahnschrift Condensed, Bahnschrift, Segoe UI");
        public static readonly FontFamily Body = new FontFamily("Segoe UI Variable Text, Segoe UI");
        public static readonly FontFamily Icons = new FontFamily("Segoe Fluent Icons, Segoe MDL2 Assets");

        public static SolidColorBrush Solid(Color c, double opacity = 1)
        {
            var b = new SolidColorBrush(Color.FromArgb((byte)(opacity * 255), c.R, c.G, c.B));
            b.Freeze();
            return b;
        }

        public static SolidColorBrush White(double opacity = 1) => Solid(Colors.White, opacity);
        public static SolidColorBrush Black(double opacity = 1) => Solid(Colors.Black, opacity);
        public static readonly SolidColorBrush PanelBrush = Solid(Color.FromRgb(18, 18, 22), 0.97);

        public static TextBlock Text(string text, double size, FontWeight weight, Brush fg = null,
                                     FontFamily family = null)
        {
            return new TextBlock
            {
                Text = text,
                FontSize = size,
                FontWeight = weight,
                FontFamily = family ?? Body,
                Foreground = fg ?? White(),
                TextTrimming = TextTrimming.CharacterEllipsis,
            };
        }

        public static TextBlock Icon(string glyph, double size, Brush fg = null) => new TextBlock
        {
            Text = glyph,
            FontFamily = Icons,
            FontSize = size,
            Foreground = fg ?? White(),
            HorizontalAlignment = HorizontalAlignment.Center,
            VerticalAlignment = VerticalAlignment.Center,
        };

        /// <summary>Rend n'importe quel élément cliquable, avec un léger survol.</summary>
        public static Border Clickable(UIElement content, Action onClick, double radius = 10,
                                       Brush normal = null, Brush hover = null, Thickness? padding = null)
        {
            var normalBrush = normal ?? Brushes.Transparent;
            var hoverBrush = hover ?? White(0.1);
            var b = new Border
            {
                Child = content,
                CornerRadius = new CornerRadius(radius),
                Background = normalBrush,
                Padding = padding ?? new Thickness(0),
                Cursor = Cursors.Hand,
            };
            b.MouseEnter += (s, e) => b.Background = hoverBrush;
            b.MouseLeave += (s, e) => b.Background = normalBrush;
            b.MouseLeftButtonUp += (s, e) => { e.Handled = true; onClick?.Invoke(); };
            return b;
        }

        public static Border IconButton(string glyph, Action onClick, double size = 15, bool active = false)
        {
            var icon = Icon(glyph, size, active ? White() : White(0.65));
            var b = Clickable(icon, onClick, 18, active ? White(0.18) : null);
            b.Width = 36;
            b.Height = 36;
            return b;
        }

        public static Border Pill(string text, Action onClick, bool filled, string glyph = null)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal };
            var fg = filled ? Black() : White();
            if (glyph != null)
            {
                var ic = Icon(glyph, 12, fg);
                ic.Margin = new Thickness(0, 0, 7, 0);
                row.Children.Add(ic);
            }
            row.Children.Add(Text(text, 13, FontWeights.Bold, fg));
            return Clickable(row, onClick, 18,
                filled ? White() : White(0.16), filled ? White(0.85) : White(0.25),
                new Thickness(18, 8, 18, 8));
        }

        /// <summary>Image distante (pochette, photo d'artiste) aux coins arrondis.</summary>
        public static Border RemoteImage(string url, double width, double height, double radius, bool circle = false)
        {
            var border = new Border
            {
                Width = width,
                Height = height,
                CornerRadius = new CornerRadius(circle ? width / 2 : radius),
                Background = White(0.08),
            };
            if (!string.IsNullOrEmpty(url))
            {
                try
                {
                    var bmp = new BitmapImage();
                    bmp.BeginInit();
                    bmp.UriSource = new Uri(url);
                    bmp.DecodePixelWidth = (int)Math.Max(64, width * 2);
                    bmp.CacheOption = BitmapCacheOption.OnLoad;
                    bmp.EndInit();
                    border.Background = new ImageBrush(bmp) { Stretch = Stretch.UniformToFill };
                }
                catch { }
            }
            return border;
        }

        public static Border ImageBox(BitmapSource image, double size, double radius)
        {
            return new Border
            {
                Width = size,
                Height = size,
                CornerRadius = new CornerRadius(radius),
                Background = image != null ? new ImageBrush(image) { Stretch = Stretch.UniformToFill } : (Brush)White(0.08),
            };
        }

        public static void Animate(DependencyObject target, DependencyProperty prop, double from, double to,
                                   double seconds, bool forever = false, bool autoReverse = false,
                                   IEasingFunction ease = null)
        {
            var anim = new DoubleAnimation(from, to, TimeSpan.FromSeconds(seconds))
            {
                AutoReverse = autoReverse,
                EasingFunction = ease ?? new SineEase { EasingMode = EasingMode.EaseInOut },
            };
            if (forever) anim.RepeatBehavior = RepeatBehavior.Forever;
            if (target is UIElement ui) ui.BeginAnimation(prop, anim);
            else if (target is Animatable a) a.BeginAnimation(prop, anim);
        }

        public static void FadeTo(UIElement el, double to, double seconds = 0.3)
        {
            el.BeginAnimation(UIElement.OpacityProperty,
                new DoubleAnimation(to, TimeSpan.FromSeconds(seconds)) { EasingFunction = new QuadraticEase() });
        }

        /// <summary>Interrupteur on/off façon macOS.</summary>
        public static Border Switch(string label, Func<bool> get, Action<bool> set)
        {
            var knob = new Border { Width = 16, Height = 16, CornerRadius = new CornerRadius(8), Background = White() };
            var track = new Border { Width = 34, Height = 20, CornerRadius = new CornerRadius(10), Padding = new Thickness(2), Child = knob };
            var labelText = Text(label, 13, FontWeights.Medium);
            labelText.VerticalAlignment = VerticalAlignment.Center;
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            grid.Children.Add(labelText);
            Grid.SetColumn(track, 1);
            grid.Children.Add(track);

            void Refresh()
            {
                bool on = get();
                track.Background = on ? Solid(Color.FromRgb(48, 209, 88)) : White(0.2);
                knob.HorizontalAlignment = on ? HorizontalAlignment.Right : HorizontalAlignment.Left;
            }
            Refresh();
            var row = Clickable(grid, () => { set(!get()); Refresh(); }, 8, null, White(0.06), new Thickness(4, 5, 4, 5));
            return row;
        }

        public static TextBox Field(string placeholder, double size = 14)
        {
            return new TextBox
            {
                FontSize = size,
                FontFamily = Body,
                Foreground = White(),
                CaretBrush = White(),
                Background = White(0.08),
                BorderThickness = new Thickness(0),
                Padding = new Thickness(10, 8, 10, 8),
                ToolTip = placeholder,
            };
        }
    }
}
