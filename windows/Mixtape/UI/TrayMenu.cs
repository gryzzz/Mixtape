using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Automation.Peers;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Mixtape.Core;
using Forms = System.Windows.Forms;

namespace Mixtape.UI
{
    /// <summary>Une ligne du menu Mixtape (l'apparence est décidée par TrayMenu).</summary>
    public sealed class MenuEntry
    {
        public enum Kinds { Action, Separator, Header, Buttons }

        public Kinds Kind;
        public string Glyph;              // icône Segoe
        public string Emoji;              // à la place de l'icône : l'emoji en couleur
        public string Text;
        public string Hint;               // à droite, en gris : raccourci ou choix en cours
        public bool? Checked;             // null : pas de coche possible
        public bool Enabled = true;
        public bool KeepOpen;             // réglage : le menu reste ouvert pour voir l'effet
        public Func<Task> Run;
        public List<MenuEntry> Children;  // sous-menu, ou boutons côte à côte

        public static MenuEntry Do(string glyph, string text, Action run, string hint = null, bool enabled = true) =>
            new MenuEntry { Glyph = glyph, Text = text, Hint = hint, Enabled = enabled, Run = Wrap(run) };

        /// <summary>Un réglage à cocher : le menu reste ouvert.</summary>
        public static MenuEntry Toggle(string glyph, string text, bool on, Action run, bool enabled = true) =>
            new MenuEntry { Glyph = glyph, Text = text, Checked = on && enabled, Enabled = enabled, KeepOpen = true, Run = Wrap(run) };

        public static MenuEntry Sub(string glyph, string text, string hint, List<MenuEntry> children) =>
            new MenuEntry { Glyph = glyph, Text = text, Hint = hint, Children = children };

        public static MenuEntry Line() => new MenuEntry { Kind = Kinds.Separator };
        public static MenuEntry Title(string text) => new MenuEntry { Kind = Kinds.Header, Text = text };
        public static MenuEntry Row(params MenuEntry[] buttons) => new MenuEntry { Kind = Kinds.Buttons, Children = buttons.ToList() };

        private static Func<Task> Wrap(Action run) => () => { run(); return Task.CompletedTask; };
    }

    /// <summary>
    /// Menu de l'icône près de l'horloge, dessiné par Mixtape : fond sombre, icônes, coches, sous-menus qui
    /// s'ouvrent sur place. Une fenêtre par ouverture, jetée à la fermeture : rien ne s'accumule.
    /// </summary>
    public sealed class TrayMenu : Window
    {
        private readonly Func<List<MenuEntry>> _build;
        private readonly Rectangle _anchor;
        private readonly Forms.Screen _screen;
        private readonly Action<bool> _closed;
        private readonly StackPanel _rows = new StackPanel { Margin = new Thickness(6) };
        private readonly ScrollViewer _scroll;
        private readonly List<Row> _items = new List<Row>();     // ce que le clavier peut atteindre
        private readonly List<string> _path = new List<string>(); // sous-menus ouverts, par leur texte
        private int _selected = -1;
        private bool _closing, _placing, _byEscape;
        private System.Drawing.Point _mouse = Forms.Cursor.Position;

        /// <param name="build">Refait la liste : appelé à l'ouverture et après chaque réglage.</param>
        /// <param name="anchor">Rectangle en pixels près duquel ouvrir (icône ou bouton).</param>
        /// <param name="closed">Appelé à la fermeture ; vrai si c'est avec Échap.</param>
        public TrayMenu(Func<List<MenuEntry>> build, Rectangle anchor, Action<bool> closed = null)
        {
            _build = build;
            _anchor = anchor;
            _closed = closed;
            _screen = Forms.Screen.FromPoint(new System.Drawing.Point(anchor.X + anchor.Width / 2, anchor.Y + anchor.Height / 2));
            Title = "Mixtape";
            WindowStyle = WindowStyle.None;
            AllowsTransparency = true;
            Background = System.Windows.Media.Brushes.Transparent;
            ResizeMode = ResizeMode.NoResize;
            Topmost = true;
            ShowInTaskbar = false;
            Focusable = true;
            FocusVisualStyle = null;
            Width = 300;
            SizeToContent = SizeToContent.Height;
            _scroll = new ScrollViewer { Content = _rows, VerticalScrollBarVisibility = ScrollBarVisibility.Hidden, Focusable = false };
            Content = new Border
            {
                Background = Ui.Solid(System.Windows.Media.Color.FromRgb(22, 22, 27), 0.95),
                CornerRadius = new CornerRadius(14),
                BorderBrush = Ui.White(0.13),
                BorderThickness = new Thickness(1),
                Child = _scroll,
            };
            AltTab.Hide(this);
            Deactivated += (s, e) => Dismiss();
            PreviewKeyDown += OnKey;
            SizeChanged += (s, e) => Place();   // un sous-menu plus grand reste collé à l'icône
        }

        public void Open()
        {
            Render(-1);
            Opacity = 0;   // invisible le temps d'arriver au bon endroit
            Show();
            Place();
            Activate();    // sans ça, un clic dehors ne fermerait pas le menu
            Focus();
            if (SystemParameters.ClientAreaAnimation) Ui.FadeTo(this, 1, 0.12);
            else Opacity = 1;
        }

        public void Dismiss(bool byEscape = false)
        {
            if (_closing) return;
            _closing = true;   // Close() déclenche Deactivated : pas deux fois
            _byEscape = byEscape;
            Close();
        }

        protected override void OnClosing(System.ComponentModel.CancelEventArgs e)
        {
            _closing = true;   // fermée par Alt + F4 ou à l'arrêt de l'app
            base.OnClosing(e);
        }

        protected override void OnClosed(EventArgs e)
        {
            base.OnClosed(e);
            _closed?.Invoke(_byEscape);
        }

        private void Place()
        {
            var hwnd = new WindowInteropHelper(this).Handle;
            if (_placing || _screen == null || hwnd == IntPtr.Zero || !IsVisible) return;
            _placing = true;
            try
            {
                // deux passages : sur un écran à l'agrandissement différent, la taille en pixels change en arrivant
                for (int pass = 0; pass < 2; pass++)
                {
                    double k = VisualTreeHelper.GetDpi(this).DpiScaleX;
                    int gap = (int)Math.Round(8 * k);
                    _scroll.MaxHeight = Math.Max(120, (_screen.WorkingArea.Height - 2 * gap) / k - 2);
                    UpdateLayout();
                    var (x, y) = MenuPlace.Corner(_screen.WorkingArea, _anchor, (int)Math.Ceiling(ActualWidth * k), (int)Math.Ceiling(ActualHeight * k), gap);
                    Native.MoveTo(hwnd, x, y);
                }
            }
            finally { _placing = false; }
        }

        // ── Contenu ────────────────────────────────────────────────

        private void Render(int select)
        {
            var page = _build();
            MenuEntry parent = null;
            for (int i = 0; i < _path.Count; i++)
            {
                var next = page.FirstOrDefault(e => e.Kind == MenuEntry.Kinds.Action && e.Children != null && e.Text == _path[i]);
                if (next == null) { _path.RemoveRange(i, _path.Count - i); break; }   // sous-menu disparu : on remonte
                parent = next;
                page = next.Children;
            }

            _rows.Children.Clear();
            _items.Clear();
            _selected = -1;
            if (parent != null)
            {
                AddRow(new MenuEntry { Glyph = "\uE72B", Text = parent.Text }, back: true);
                _rows.Children.Add(Line());
            }
            foreach (var entry in page)
            {
                switch (entry.Kind)
                {
                    case MenuEntry.Kinds.Separator: _rows.Children.Add(Line()); break;
                    case MenuEntry.Kinds.Header:
                        var title = Ui.Text(entry.Text, 11, FontWeights.SemiBold, Ui.White(0.5));
                        title.Margin = new Thickness(10, 5, 10, 4);
                        _rows.Children.Add(title);
                        break;
                    case MenuEntry.Kinds.Buttons: AddButtons(entry); break;
                    default: AddRow(entry); break;
                }
            }
            if (select >= 0 && _items.Count > 0) Select(Math.Min(select, _items.Count - 1));
            else Focus();
        }

        private static Border Line() => new Border { Height = 1, Background = Ui.White(0.09), Margin = new Thickness(8, 5, 8, 5) };

        private void AddRow(MenuEntry entry, bool back = false)
        {
            double fade = entry.Enabled ? 1 : 0.35;
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(28) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            FrameworkElement icon;
            if (entry.Emoji != null)
            {
                icon = EmojiImages.Create(entry.Emoji, 18);
                icon.Opacity = 1;
            }
            else icon = Ui.Icon(entry.Glyph ?? "", 14, Ui.White(0.8 * fade));
            icon.HorizontalAlignment = HorizontalAlignment.Left;
            icon.VerticalAlignment = VerticalAlignment.Center;
            grid.Children.Add(icon);

            var text = Ui.Text(entry.Text, 13, back ? FontWeights.Bold : FontWeights.Medium, Ui.White(fade));
            text.VerticalAlignment = VerticalAlignment.Center;
            Grid.SetColumn(text, 1);
            grid.Children.Add(text);

            var right = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(10, 0, 0, 0) };
            if (!string.IsNullOrEmpty(entry.Hint))
            {
                var hint = Ui.Text(entry.Hint, 11, FontWeights.Normal, Ui.White(0.5));
                hint.VerticalAlignment = VerticalAlignment.Center;
                hint.MaxWidth = 120;
                right.Children.Add(hint);
            }
            if (entry.Checked == true) right.Children.Add(Ui.Icon("\uE73E", 13));
            if (entry.Children != null)
            {
                var arrow = Ui.Icon("\uE76C", 10, Ui.White(0.5));
                arrow.Margin = new Thickness(8, 0, 0, 0);
                right.Children.Add(arrow);
            }
            Grid.SetColumn(right, 2);
            grid.Children.Add(right);

            var row = new Row(entry, back, line: _rows.Children.Count)
            {
                Child = grid,
                MinHeight = 32,
                CornerRadius = new CornerRadius(8),
                Padding = new Thickness(10, 5, 10, 5),
            };
            AddItem(row);
            _rows.Children.Add(row);
        }

        /// <summary>Boutons côte à côte (précédent, lecture, suivant, cœur).</summary>
        private void AddButtons(MenuEntry entry)
        {
            var line = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center };
            foreach (var button in entry.Children)
            {
                var row = new Row(button, false, line: _rows.Children.Count)
                {
                    Child = Ui.Icon(button.Glyph, 16, Ui.White(button.Enabled ? 0.95 : 0.35)),
                    Width = 52,
                    Height = 36,
                    Margin = new Thickness(4, 1, 4, 1),
                    CornerRadius = new CornerRadius(8),
                    ToolTip = button.Text,
                };
                AddItem(row);
                line.Children.Add(row);
            }
            _rows.Children.Add(line);
        }

        private void AddItem(Row row)
        {
            row.Background = System.Windows.Media.Brushes.Transparent;   // toute la ligne reçoit la souris
            row.Focusable = true;
            row.FocusVisualStyle = null;
            AutomationProperties.SetName(row, row.Entry.Text);
            if (!row.Entry.Enabled) { row.Focusable = false; row.IsEnabled = false; return; }
            row.Cursor = Cursors.Hand;
            int index = _items.Count;
            _items.Add(row);
            row.MouseMove += (s, e) =>
            {
                // une ligne qui apparaît sous une souris immobile ne vole pas la sélection du clavier
                var at = Forms.Cursor.Position;
                if (at == _mouse) return;
                _mouse = at;
                if (_selected != index) Select(index, scroll: false);
            };
            // une ligne d'une page déjà remplacée ne compte plus
            row.MouseLeave += (s, e) => { if (_selected == index && _items[index] == row) Select(-1); };
            row.MouseLeftButtonUp += (s, e) => { e.Handled = true; Choose(row); };
        }

        private void Select(int index, bool scroll = true)
        {
            if (_selected >= 0 && _selected < _items.Count) _items[_selected].Background = System.Windows.Media.Brushes.Transparent;
            _selected = index;
            if (index < 0) { Focus(); return; }
            var row = _items[index];
            row.Background = Ui.White(0.12);
            row.Focus();   // le narrateur de Windows lit la ligne choisie
            if (scroll) row.BringIntoView();
        }

        // ── Clavier et clics ───────────────────────────────────────

        private void OnKey(object sender, KeyEventArgs e)
        {
            var current = _selected >= 0 && _selected < _items.Count ? _items[_selected] : null;
            var lines = _items.Select(i => i.Line).ToList();
            switch (e.Key)
            {
                case Key.Escape: Dismiss(byEscape: true); break;
                case Key.Down: Select(MenuNav.Vertical(lines, _selected, 1)); break;
                case Key.Up: Select(MenuNav.Vertical(lines, _selected, -1)); break;
                case Key.Tab: Select(MenuNav.Next(_items.Count, _selected, Keyboard.Modifiers.HasFlag(ModifierKeys.Shift) ? -1 : 1)); break;
                case Key.Home: if (_items.Count > 0) Select(0); break;
                case Key.End: if (_items.Count > 0) Select(_items.Count - 1); break;
                case Key.Right:
                    if (current?.Entry.Children != null) Choose(current);
                    else if (current != null) Select(MenuNav.Beside(lines, _selected, 1));
                    break;
                case Key.Left:
                    if (current != null && MenuNav.Beside(lines, _selected, -1) != _selected) Select(MenuNav.Beside(lines, _selected, -1));
                    else if (_path.Count > 0) GoBack();
                    break;
                case Key.Back: if (_path.Count > 0) GoBack(); break;
                case Key.Enter:
                case Key.Space: if (current != null && !e.IsRepeat) Choose(current); break;
                default: return;
            }
            e.Handled = true;
        }

        private void GoBack()
        {
            var from = _path[_path.Count - 1];
            _path.RemoveAt(_path.Count - 1);
            Render(-1);
            int index = _items.FindIndex(i => i.Entry.Children != null && i.Entry.Text == from);
            if (index >= 0) Select(index);
        }

        private async void Choose(Row row)
        {
            if (_closing) return;
            var entry = row.Entry;
            if (row.Back) { GoBack(); return; }
            if (entry.Children != null)
            {
                _path.Add(entry.Text);
                Render(1);   // 0 : la ligne « retour »
                _scroll.ScrollToTop();
                return;
            }
            if (!entry.KeepOpen)
            {
                // le menu part d'abord : l'action peut ouvrir une fenêtre, une question, ou quitter
                Dismiss();
                Dispatcher.BeginInvoke(new Action(async () =>
                {
                    try { await entry.Run(); }
                    catch (Exception ex) { Log.Error("menu", ex); }
                }), DispatcherPriority.Background);
                return;
            }
            try { await entry.Run(); }
            catch (Exception ex) { Log.Error("menu", ex); }
            Update();
            // lecture, titre suivant : l'app de musique répond avec un petit retard
            await Task.Delay(700);
            Update();
        }

        private void Update()
        {
            if (!_closing) Render(_selected);
        }

        /// <summary>Une ligne ou un bouton, lisible par le narrateur de Windows.</summary>
        private sealed class Row : Border
        {
            public readonly MenuEntry Entry;
            public readonly bool Back;
            public readonly int Line;   // les boutons côte à côte partagent la même

            public Row(MenuEntry entry, bool back, int line) { Entry = entry; Back = back; Line = line; }

            protected override AutomationPeer OnCreateAutomationPeer() => new Peer(this);

            private sealed class Peer : FrameworkElementAutomationPeer
            {
                public Peer(Row row) : base(row) { }
                protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.MenuItem;
                protected override string GetItemStatusCore() => ((Row)Owner).Entry.Checked == true ? "✓" : "";
            }
        }
    }

    /// <summary>Où poser le menu, en pixels.</summary>
    public static class MenuPlace
    {
        /// <summary>
        /// Centré sur l'icône, au-dessus si elle est dans la moitié basse de l'écran, sinon en dessous ;
        /// toujours entier dans `area` (l'écran sans la barre des tâches).
        /// </summary>
        public static (int X, int Y) Corner(Rectangle area, Rectangle anchor, int width, int height, int gap)
        {
            int x = anchor.X + anchor.Width / 2 - width / 2;
            bool above = anchor.Y + anchor.Height / 2 > area.Y + area.Height / 2;
            int y = above ? anchor.Y - gap - height : anchor.Y + anchor.Height + gap;
            return (Keep(x, area.X + gap, area.X + area.Width - gap - width),
                    Keep(y, area.Y + gap, area.Y + area.Height - gap - height));
        }

        // trop grand pour l'écran : le haut (ou la gauche) reste visible
        private static int Keep(int value, int min, int max) => Math.Max(min, Math.Min(value, max));
    }

    /// <summary>Déplacements au clavier : `lines` donne la ligne de chaque élément (des boutons côte à côte ont la même).</summary>
    public static class MenuNav
    {
        /// <summary>Élément suivant ou précédent, en boucle. Rien de choisi : le premier, ou le dernier.</summary>
        public static int Next(int count, int from, int step)
        {
            if (count == 0) return -1;
            if (from < 0) return step > 0 ? 0 : count - 1;
            return (from + step + count) % count;
        }

        /// <summary>Haut / bas : saute les autres boutons de la même ligne, arrive sur le premier de la ligne.</summary>
        public static int Vertical(IReadOnlyList<int> lines, int from, int step)
        {
            int i = Next(lines.Count, from, step);
            if (i < 0) return i;
            for (int n = 0; n < lines.Count && from >= 0 && lines[i] == lines[from]; n++) i = Next(lines.Count, i, step);
            while (i > 0 && lines[i - 1] == lines[i]) i--;
            return i;
        }

        /// <summary>Gauche / droite : le bouton d'à côté, sur la même ligne seulement.</summary>
        public static int Beside(IReadOnlyList<int> lines, int from, int step)
        {
            int i = from + step;
            return i >= 0 && i < lines.Count && lines[i] == lines[from] ? i : from;
        }
    }

    /// <summary>Les petites fenêtres de Mixtape n'ont rien à faire dans Alt + Tab.</summary>
    public static class AltTab
    {
        private const int GWL_EXSTYLE = -20, WS_EX_TOOLWINDOW = 0x80, WS_EX_APPWINDOW = 0x40000;

        [DllImport("user32.dll")]
        private static extern int GetWindowLong(IntPtr hWnd, int index);

        [DllImport("user32.dll")]
        private static extern int SetWindowLong(IntPtr hWnd, int index, int value);

        public static void Hide(Window window)
        {
            window.SourceInitialized += (s, e) =>
            {
                var hwnd = new WindowInteropHelper(window).Handle;
                SetWindowLong(hwnd, GWL_EXSTYLE, (GetWindowLong(hwnd, GWL_EXSTYLE) & ~WS_EX_APPWINDOW) | WS_EX_TOOLWINDOW);
            };
        }
    }
}
