using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Mixtape.Core;

namespace Mixtape.UI
{
    /// <summary>
    /// Emojis en couleur : WPF n'affiche les emojis qu'en noir et blanc, donc on utilise
    /// les images Twemoji (CC-BY 4.0) livrées avec l'app (dossier Emoji).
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
}
