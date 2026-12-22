using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>
    /// Emojis en couleur : WPF n'affiche les emojis qu'en noir et blanc, donc on utilise
    /// les images Fluent Emoji 3D (Microsoft, MIT ; drapeaux Twemoji, CC-BY 4.0) livrées avec l'app (dossier Emoji).
    /// </summary>
    public static class EmojiImages
    {
        private static readonly Dictionary<string, BitmapImage> Cache = new Dictionary<string, BitmapImage>();

        /// <summary>Nom du fichier Twemoji : points de code en hexadécimal, sans FE0F.</summary>
        public static string FileName(string emoji)
        {
            var codes = new List<string>();
            for (int i = 0; i < emoji.Length; i++)
            {
                int cp = char.ConvertToUtf32(emoji, i);
                if (char.IsHighSurrogate(emoji[i])) i++;
                codes.Add(cp.ToString("x"));
            }
            if (!codes.Contains("200d")) codes.RemoveAll(c => c == "fe0f");
            return string.Join("-", codes) + ".png";
        }

        private static BitmapImage Load(string emoji)
        {
            if (Cache.TryGetValue(emoji, out var cached)) return cached;
            BitmapImage img = null;
            try
            {
                img = new BitmapImage();
                img.BeginInit();
                img.UriSource = new Uri("pack://application:,,,/Emoji/" + FileName(emoji));
                img.CacheOption = BitmapCacheOption.OnLoad;
                img.EndInit();
                img.Freeze();
            }
            catch { img = null; }
            Cache[emoji] = img;
            return img;
        }

        /// <summary>Un emoji prêt à animer, invisible au départ.</summary>
        public static FrameworkElement Create(string emoji, double size)
        {
            var bmp = Load(emoji);
            if (bmp != null)
            {
                var image = new Image { Source = bmp, Width = size, Height = size, Opacity = 0, IsHitTestVisible = false };
                RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.HighQuality);
                return image;
            }
            return new TextBlock
            {
                Text = emoji,
                FontFamily = new FontFamily("Segoe UI Emoji"),
                FontSize = size * 0.85,
                Width = size,
                Height = size,
                Foreground = Brushes.White,
                Opacity = 0,
                IsHitTestVisible = false,
            };
        }
    }

    /// <summary>Range chaque emoji au bout de la ligne de son mot, du côté du mot (même règle que sur Mac).</summary>
    public static class EmojiSides
    {
        /// <summary>Un mot de la première moitié : à gauche ; le milieu et la fin : à droite.</summary>
        public static bool Left(int place, int count) => place + 0.5 < count / 2.0;

        /// <summary>
        /// Place de l'emoji pour EmojiBeside : impair à gauche, pair à droite, de plus en plus loin du texte.
        /// `left` et `right` comptent les emojis déjà posés de chaque côté de cette ligne.
        /// </summary>
        public static int Step(int place, int count, ref int left, ref int right) =>
            Left(place, count) ? 2 * left++ + 1 : 2 * right++;
    }

    /// <summary>
    /// Un emoji qui jaillit quand son mot est chanté. Chaque famille a son mouvement : le cœur bat, la flamme
    /// vacille, la voiture traverse… Tout est retiré à la fin : rien ne tourne ensuite.
    /// </summary>
    public sealed class EmojiBurst : Canvas
    {
        private readonly string _emoji;
        private readonly double _size;
        /// <summary>-1 : à gauche des paroles, 1 : à droite, 0 : au-dessus. Le mouvement s'éloigne toujours du texte.</summary>
        private readonly int _side;
        /// <summary>Hauteur des mouvements (moins d'1 quand une autre ligne est juste au-dessus)</summary>
        private readonly double _rise;

        /// <summary>Emojis dessinés tournés vers la gauche : retournés quand ils roulent vers la droite.</summary>
        private static readonly HashSet<string> FacingLeft = new HashSet<string>
            { "🚗", "🏎", "🚙", "🚕", "🚓", "🚑", "🚒", "🚌", "🚚", "🚛", "🚜", "🛻", "🚲", "🛵", "🏍", "🛴", "🐎", "🏇",
              "🏃", "🚶", "🚴", "🚢", "🚤", "🛥", "⛵", "🚁" };

        public EmojiBurst(string emoji, double size, int side, double rise)
        {
            _emoji = emoji;
            _size = size;
            _side = side;
            _rise = rise;
            Width = size;
            Height = size;
            IsHitTestVisible = false;
        }

        public void Fire()
        {
            if (Perf.Light || !SystemParameters.ClientAreaAnimation) { Fade(); return; }
            int dir = _side < 0 ? -1 : 1;
            switch (EmojiWords.Motion(_emoji))
            {
                case EmojiMotion.Beat:
                {
                    var p = new Part(this, 1, 0, 2.1);
                    p.Scale((0, 0.2), (0.22, 1.12), (0.36, 1), (0.6, 1), (0.7, 1.3), (0.82, 1.02), (0.92, 1.2), (1.08, 1),
                            (1.3, 1), (1.4, 1.3), (1.52, 1.02), (1.62, 1.2), (1.78, 1), (2.1, 0.8));
                    p.Y((0, 0.1), (0.3, 0), (1.5, 0), (2.1, -0.35));
                    break;
                }
                case EmojiMotion.Flicker:
                {
                    var p = new Part(this, 1, 0, 2.0, bottom: true);
                    p.ScaleX((0, 0.2), (0.24, 1.1), (0.42, 0.94), (0.62, 1.06), (0.8, 0.9), (1.0, 1.05), (1.2, 0.92), (1.45, 1.02), (2.0, 0.7));
                    p.ScaleY((0, 0.2), (0.24, 1.18), (0.42, 0.98), (0.62, 1.2), (0.8, 1.02), (1.0, 1.24), (1.2, 1.04), (1.45, 1.2), (2.0, 0.9));
                    p.Turn((0, -8), (0.3, 5), (0.55, -5), (0.8, 6), (1.05, -4), (1.3, 5), (1.6, -3), (2.0, 4));
                    p.Y((0, 0), (0.5, 0), (2.0, -0.8));
                    break;
                }
                case EmojiMotion.Fall:
                    for (int i = 0; i < 3; i++)
                    {
                        double at = i * 0.17, x = _side == 0 ? (i - 1) * 0.75 : dir * i * 0.7, w = i % 2 == 0 ? 0.2 : -0.2;
                        var p = new Part(this, 0.72, at, 1.95);
                        p.Scale((0, 0.3), (0.25, 1), (1.95, 0.95));
                        p.X((0, x - w), (0.45, x + w), (0.95, x - w), (1.45, x + w * 0.7), (1.95, x));
                        p.Y((0, -1.45), (1.95, 0));
                        p.Turn((0, -22), (0.45, 20), (0.95, -20), (1.45, 16), (1.95, -8));
                    }
                    break;
                case EmojiMotion.Drive:
                {
                    var p = new Part(this, 1, 0, 1.8, flip: FacingLeft.Contains(_emoji.Replace("\uFE0F", "")) == dir > 0);
                    p.Scale((0, 0.3), (0.2, 1.08), (0.34, 1), (1.8, 1));
                    p.X((0, 0), (0.25, 0.05 * dir), (1.8, 2.5 * dir));
                    p.Turn((0, 0), (0.3, -7 * dir), (0.7, -3 * dir), (1.8, 0));
                    p.Y((0, 0), (0.5, -0.05), (0.75, 0), (1.0, -0.05), (1.25, 0), (1.8, 0));
                    break;
                }
                case EmojiMotion.Rain:
                    for (int i = 0; i < 6; i++)
                    {
                        // éventail : montent en s'écartant, puis retombent à leur hauteur de départ
                        double spread = _side == 0 ? (i - 2.5) * 0.5 : dir * i * 0.38;
                        double top = i % 2 == 0 ? -1.5 : -1.1, at = i * 0.07;
                        var p = new Part(this, 0.58, at, 1.8);
                        p.Scale((0, 0.2), (0.22, 1.1), (0.36, 1), (1.8, 0.9));
                        p.X((0, _side == 0 ? 0 : spread * 0.3), (0.6, spread * 0.75), (1.8, spread));
                        p.Y((0, 0), (0.6, top), (1.8, 0));
                        p.Turn((0, 0), (0.6, i % 2 == 0 ? -14 : 14), (1.8, i % 2 == 0 ? 24 : -24));
                    }
                    break;
                case EmojiMotion.Sway:
                {
                    var p = new Part(this, 1, 0, 2.3, bottom: true);
                    p.Scale((0, 0.2), (0.24, 1.14), (0.38, 1), (2.3, 1));
                    p.Turn((0, -18), (0.45, 15), (0.9, -15), (1.35, 13), (1.8, -10), (2.3, 0));
                    p.Y((0, 0), (1.7, 0), (2.3, -0.3));
                    break;
                }
                case EmojiMotion.Shake:
                {
                    var p = new Part(this, 1, 0, 1.7);
                    p.Scale((0, 0.2), (0.2, 1.22), (0.34, 1), (1.7, 0.95));
                    var x = new List<(double, double)> { (0, 0) };
                    var turn = new List<(double, double)> { (0, 0) };
                    for (int i = 1; i <= 14; i++)
                    {
                        double k = (i % 2 == 0 ? 1 : -1) * (1 - i / 18.0);
                        x.Add((0.2 + i * 0.07, 0.07 * k));
                        turn.Add((0.2 + i * 0.07, 9 * k));
                    }
                    x.Add((1.7, 0)); turn.Add((1.7, 0));
                    p.X(x.ToArray());
                    p.Turn(turn.ToArray());
                    break;
                }
                default:
                {
                    var p = new Part(this, 1, 0, 2.2);
                    p.Scale((0, 0.2), (0.2, 1.24), (0.34, 0.92), (0.48, 1.06), (0.62, 1), (1.5, 1), (2.2, 0.85));
                    p.Turn((0, -30), (0.25, 14), (0.42, -6), (0.6, 6), (1.5, 6), (2.2, 22));
                    p.Y((0, 0.15), (0.24, -0.35), (0.48, 0), (0.62, -0.06), (0.76, 0), (1.5, 0), (2.2, -1.2));
                    break;
                }
            }
        }

        /// <summary>Animations de Windows coupées, ou PC sans carte graphique : apparition simple.</summary>
        private void Fade()
        {
            var el = EmojiImages.Create(_emoji, _size);
            Children.Add(el);
            Appear(el, 0, 1.8);
        }

        private void Appear(FrameworkElement el, double at, double seconds)
        {
            var fade = Keys((0, 0), (0.14, 1), (seconds - 0.5, 1), (seconds, 0));
            fade.BeginTime = TimeSpan.FromSeconds(at);
            fade.Completed += (s, e) => Children.Remove(el);
            el.BeginAnimation(OpacityProperty, fade);
        }

        private static DoubleAnimationUsingKeyFrames Keys(params (double at, double value)[] keys)
        {
            var a = new DoubleAnimationUsingKeyFrames();
            var ease = new SineEase { EasingMode = EasingMode.EaseInOut };
            foreach (var (at, value) in keys)
                a.KeyFrames.Add(new EasingDoubleKeyFrame(value, KeyTime.FromTimeSpan(TimeSpan.FromSeconds(at)), ease));
            return a;
        }

        /// <summary>Un exemplaire de l'emoji. Positions en fraction de la taille du groupe (Y négatif = vers le haut).</summary>
        private sealed class Part
        {
            private readonly EmojiBurst _owner;
            private readonly TimeSpan _at;
            private readonly double _flip;
            private readonly ScaleTransform _scale = new ScaleTransform(1, 1);
            private readonly RotateTransform _turn = new RotateTransform();
            private readonly TranslateTransform _move = new TranslateTransform();

            public Part(EmojiBurst owner, double k, double at, double seconds, bool bottom = false, bool flip = false)
            {
                _owner = owner;
                _at = TimeSpan.FromSeconds(at);
                _flip = flip ? -1 : 1;
                double size = owner._size * k;
                var el = EmojiImages.Create(owner._emoji, size);
                SetLeft(el, (owner._size - size) / 2);
                SetTop(el, owner._size - size);
                el.RenderTransformOrigin = new Point(0.5, bottom ? 1 : 0.5);
                el.RenderTransform = new TransformGroup { Children = { _scale, _turn, _move } };
                owner.Children.Add(el);
                owner.Appear(el, at, seconds);
            }

            public void Scale(params (double at, double value)[] keys) { ScaleX(keys); ScaleY(keys); }
            public void ScaleX(params (double at, double value)[] keys) => Run(_scale, ScaleTransform.ScaleXProperty, keys, _flip);
            public void ScaleY(params (double at, double value)[] keys) => Run(_scale, ScaleTransform.ScaleYProperty, keys, 1);
            public void Turn(params (double at, double value)[] keys) => Run(_turn, RotateTransform.AngleProperty, keys, 1);
            public void X(params (double at, double value)[] keys) => Run(_move, TranslateTransform.XProperty, keys, _owner._size);
            public void Y(params (double at, double value)[] keys) => Run(_move, TranslateTransform.YProperty, keys, _owner._size * _owner._rise);

            private void Run(Animatable target, DependencyProperty prop, (double at, double value)[] keys, double k)
            {
                var scaled = new (double at, double value)[keys.Length];
                for (int i = 0; i < keys.Length; i++) scaled[i] = (keys[i].at, keys[i].value * k);
                var a = Keys(scaled);
                a.BeginTime = _at;
                target.BeginAnimation(prop, a);
            }
        }
    }
}
