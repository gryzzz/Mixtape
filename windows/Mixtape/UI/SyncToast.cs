using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Threading;

namespace Mixtape.UI
{
    /// <summary>Petite bulle en bas de l'écran (réglage des paroles au clavier). Ne prend pas le focus.</summary>
    public sealed class SyncToast : Window
    {
        private static SyncToast _current;
        private readonly TextBlock _text;
        private readonly DispatcherTimer _timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1.6) };

        private SyncToast()
        {
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = System.Windows.Media.Brushes.Transparent;
            Topmost = true;
            ShowActivated = false;
            ShowInTaskbar = false;
            ResizeMode = ResizeMode.NoResize;
            SizeToContent = SizeToContent.WidthAndHeight;
            Focusable = false;
            _text = Ui.Text("", 13, FontWeights.SemiBold);
            Content = new Border
            {
                Child = _text,
                Background = Ui.PanelBrush,
                CornerRadius = new CornerRadius(14),
                Padding = new Thickness(16, 9, 16, 9),
                BorderBrush = Ui.White(0.12),
                BorderThickness = new Thickness(1),
            };
            _timer.Tick += (s, e) => { _timer.Stop(); Hide(); };
        }

        public static void Flash(string text)
        {
            _current ??= new SyncToast();
            var t = _current;
            t._text.Text = text;
            if (!t.IsVisible) t.Show();
            t.UpdateLayout();
            var area = SystemParameters.WorkArea;
            t.Left = area.Left + (area.Width - t.ActualWidth) / 2;
            t.Top = area.Bottom - t.ActualHeight - 40;
            t._timer.Stop();
            t._timer.Start();
        }
    }
}
