using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Microsoft.Win32;

namespace WritingDesk;

public class DeskWindow : Window
{
    private static readonly Brush Red = Color("#AD1934"), Pink = Color("#FAEDF0"),
        Ink = Color("#252228"), Gray = Color("#625A61"), Paper = Color("#F7F5F5"),
        Line = Color("#E2DADB"), White = Brushes.White, Rail = Color("#252229");
    private readonly DeskStore store;
    private readonly DispatcherTimer ticker = new() { Interval = TimeSpan.FromSeconds(1) };
    private Practice? shown;
    private TextBlock? clock;
    private int filter;
    private bool history, full;
    private string term = "";

    public DeskWindow(DeskStore store)
    {
        this.store = store;
        Title = "Writing Desk";
        Width = 1120;
        Height = 760;
        MinWidth = 870;
        MinHeight = 580;
        FontFamily = new FontFamily("Segoe UI, Microsoft YaHei UI");
        Background = Paper;
        Foreground = Ink;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        ticker.Tick += (_, _) => Try(UpdateClock);
        ticker.Start();
        Closed += (_, _) => ticker.Stop();
        PreviewKeyDown += (_, e) =>
        {
            if (e.Key == Key.F11 && shown is not null) { FullScreen(); e.Handled = true; }
            if (e.Key == Key.Escape && full) { FullScreen(); e.Handled = true; }
        };
        ShowLibrary();
    }

    private static Brush Color(string hex) => (Brush)new BrushConverter().ConvertFromString(hex)!;
    internal static BitmapImage Decode(Stream stream)
    {
        var image = new BitmapImage();
        image.BeginInit();
        image.CacheOption = BitmapCacheOption.OnLoad;
        image.StreamSource = stream;
        image.EndInit();
        image.Freeze();
        return image;
    }
    private static TextBlock Text(string text, double size = 14, Brush? color = null, bool bold = false)
        => new() { Text = text, FontSize = size, Foreground = color ?? Ink,
            FontWeight = bold ? FontWeights.SemiBold : FontWeights.Normal, TextWrapping = TextWrapping.Wrap };

    private static Button Button(string title, Action action, bool primary = false, bool sidebar = false)
    {
        var button = new Button
        {
            Content = title, MinHeight = 35, Padding = new Thickness(13, 6, 13, 6),
            Margin = new Thickness(0, 2, 7, 2), FontSize = 14, FontWeight = FontWeights.SemiBold,
            Foreground = primary || sidebar ? White : Red, BorderBrush = sidebar || primary ? Brushes.Transparent : Line,
            Background = primary ? Red : sidebar ? Rail : White
        };
        var template = new ControlTemplate(typeof(Button));
        var border = new FrameworkElementFactory(typeof(Border));
        border.SetValue(Border.CornerRadiusProperty, new CornerRadius(8));
        border.SetValue(Border.BackgroundProperty, new TemplateBindingExtension(Control.BackgroundProperty));
        border.SetValue(Border.BorderBrushProperty, new TemplateBindingExtension(Control.BorderBrushProperty));
        border.SetValue(Border.BorderThicknessProperty, new Thickness(1));
        var content = new FrameworkElementFactory(typeof(ContentPresenter));
        content.SetValue(FrameworkElement.MarginProperty, new TemplateBindingExtension(Control.PaddingProperty));
        content.SetValue(FrameworkElement.HorizontalAlignmentProperty, HorizontalAlignment.Center);
        content.SetValue(FrameworkElement.VerticalAlignmentProperty, VerticalAlignment.Center);
        border.AppendChild(content);
        template.VisualTree = border;
        var hover = new Trigger { Property = UIElement.IsMouseOverProperty, Value = true };
        hover.Setters.Add(new Setter(UIElement.OpacityProperty, 0.83));
        var disabled = new Trigger { Property = UIElement.IsEnabledProperty, Value = false };
        disabled.Setters.Add(new Setter(UIElement.OpacityProperty, 0.42));
        template.Triggers.Add(hover);
        template.Triggers.Add(disabled);
        button.Template = template;
        button.Click += (_, _) => action();
        return button;
    }

    private static StackPanel Stack(params UIElement[] items)
    {
        var s = new StackPanel();
        foreach (var item in items) s.Children.Add(item);
        return s;
    }

    private static StackPanel Row(params UIElement[] items)
    {
        var row = Stack(items);
        row.Orientation = Orientation.Horizontal;
        return row;
    }

    private static void Dock(DockPanel parent, UIElement child, System.Windows.Controls.Dock position)
    {
        DockPanel.SetDock(child, position);
        parent.Children.Add(child);
    }

    private static Border Card(UIElement child) => new()
    {
        Child = child, Background = White, BorderBrush = Line, BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(12), Padding = new Thickness(16), Margin = new Thickness(0, 0, 0, 10)
    };

    private static TextBox Editor(string text = "", bool multiline = false) => new()
    {
        Text = text, AcceptsReturn = multiline, TextWrapping = multiline ? TextWrapping.Wrap : TextWrapping.NoWrap,
        VerticalScrollBarVisibility = multiline ? ScrollBarVisibility.Auto : ScrollBarVisibility.Hidden,
        FontSize = 16, Padding = new Thickness(10), Background = White, Foreground = Ink, BorderBrush = Line,
        CaretBrush = Red, MinHeight = 35, SpellCheck = { IsEnabled = false }
    };

    private void Try(Action work)
    {
        try { work(); }
        catch (Exception ex) { MessageBox.Show(this, ex.Message, "Writing Desk", MessageBoxButton.OK, MessageBoxImage.Warning); }
    }

    private void ShowLibrary()
    {
        shown = null;
        clock = null;
        if (full) FullScreen();
        var layout = new DockPanel();
        var rail = new DockPanel { Background = Rail, Width = 208 };
        var brand = Stack(Text("▣  Writing Desk", 21, White, true), Text("雅思学术类写作", 13, Brushes.Gainsboro));
        brand.Margin = new Thickness(20, 26, 14, 19);
        Dock(rail, brand, System.Windows.Controls.Dock.Top);
        var local = Text("题库和答案保存在本机", 12, Brushes.Gainsboro);
        local.Margin = new Thickness(20, 0, 12, 20);
        Dock(rail, local, System.Windows.Controls.Dock.Bottom);
        var navigation = new StackPanel { Margin = new Thickness(12, 0, 12, 0) };
        foreach (var (label, number) in new[] { ("题库", 0), ("小作文", 1), ("大作文", 2), ("练习记录", 3) })
            navigation.Children.Add(Button(label, () => { history = number == 3; filter = number; term = ""; ShowLibrary(); },
                filter == number, sidebar: true));
        rail.Children.Add(navigation);
        Dock(layout, rail, System.Windows.Controls.Dock.Left);

        var panel = new DockPanel { Margin = new Thickness(28, 26, 27, 15) };
        var header = new DockPanel { Margin = new Thickness(0, 0, 0, 14) };
        if (!history)
            Dock(header, Row(Button("60 分钟模考", () => Try(SetupMock)), Button("＋ 新建题目",
                () => EditQuestion(null, filter == 2 ? 2 : 1), true)), System.Windows.Controls.Dock.Right);
        header.Children.Add(Text(history ? "练习记录" : filter == 1 ? "小作文" : filter == 2 ? "大作文" : "题库", 30, bold: true));
        Dock(panel, header, System.Windows.Controls.Dock.Top);
        if (!history && store.Active is { } active)
        {
            var banner = new DockPanel();
            Dock(banner, Button("继续练习", () => ShowPractice(active), true), System.Windows.Controls.Dock.Right);
            banner.Children.Add(Text("正在计时的练习", 16, bold: true));
            Dock(panel, Card(banner), System.Windows.Controls.Dock.Top);
        }
        var cards = new StackPanel();
        if (!history)
        {
            var search = Editor(term);
            search.ToolTip = "搜索标题或题干";
            System.Windows.Automation.AutomationProperties.SetName(search, "搜索标题或题干");
            search.Margin = new Thickness(0, 0, 0, 14);
            search.TextChanged += (_, _) => { term = search.Text; Questions(cards); };
            Dock(panel, Stack(Text("搜索题目", 12, Gray), search), System.Windows.Controls.Dock.Top);
            Questions(cards);
        }
        else
        {
            if (store.Data.Practices.Count == 0) cards.Children.Add(Card(Text("暂无练习记录", 16, Gray)));
            foreach (var practice in store.Data.Practices)
            {
                var row = new DockPanel();
                Dock(row, Button(practice.Finished is null ? "继续练习" : "查看答案", () => ShowPractice(practice)),
                    System.Windows.Controls.Dock.Right);
                row.Children.Add(Stack(Text(string.Join(" / ", practice.Parts.Select(p => p.Question.Name)), 16, bold: true),
                    Text(practice.Started.ToLocalTime().ToString("yyyy-MM-dd HH:mm") + "   ·   " +
                        string.Join("  /  ", practice.Parts.Select(p => $"{DeskStore.Count(p.Answer)} 词")), 13, Gray)));
                cards.Children.Add(Card(row));
            }
        }
        panel.Children.Add(new ScrollViewer { Content = cards, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        layout.Children.Add(panel);
        Content = layout;
    }

    private void Questions(StackPanel cards)
    {
        cards.Children.Clear();
        foreach (var q in store.Data.Questions.Where(q => (filter == 0 || q.Task == filter) &&
            $"{q.Name} {q.Prompt}".Contains(term.Trim(), StringComparison.OrdinalIgnoreCase)))
        {
            var row = new DockPanel();
            Dock(row, Row(Button("编辑", () => EditQuestion(q, q.Task)), Button("开始练习 →", () => Start([q]), true)),
                System.Windows.Controls.Dock.Right);
            var title = Text(q.Name, 17, bold: true);
            title.TextWrapping = TextWrapping.NoWrap;
            title.TextTrimming = TextTrimming.CharacterEllipsis;
            row.Children.Add(Stack(Text($"Task {q.Task}    ·    {q.Minutes} 分钟    ·    {q.Pictures.Length} 张图片", 12, Red), title));
            cards.Children.Add(Card(row));
        }
        if (cards.Children.Count == 0) cards.Children.Add(Card(Stack(
            Text(term.Length > 0 ? "没有匹配的题目" : "添加你的第一道题", 20, bold: true),
            Text("可录入题干、导入小作文图表，并从题库开始计时练习。", 14, Gray))));
    }

    private Window Dialog(string title, double width, double height) => new()
    {
        Title = title, Owner = this, Width = width, Height = height, MinWidth = 480, MinHeight = 330,
        ShowInTaskbar = false, WindowStartupLocation = WindowStartupLocation.CenterOwner,
        Background = Paper, Foreground = Ink, FontFamily = FontFamily
    };

    private void EditQuestion(Question? existing, int initial)
    {
        var dialog = Dialog(existing is null ? "新建题目" : "编辑题目", 680, 625);
        var layout = new DockPanel { Margin = new Thickness(24) };
        var kind = new ComboBox { ItemsSource = new[] { "Task 1 · 小作文", "Task 2 · 大作文" },
            SelectedIndex = initial - 1, IsEnabled = existing is null, MinHeight = 34 };
        var title = Editor(existing?.Title ?? "");
        var prompt = Editor(existing?.Prompt ?? "", multiline: true);
        var images = new Dictionary<string, byte[]>();
        var pictures = existing?.Pictures.ToList() ?? [];
        var listing = new StackPanel();
        void UpdatePictures()
        {
            listing.Children.Clear();
            foreach (var pic in pictures)
            {
                var row = new DockPanel();
                Dock(row, Button("移除", () => { pictures.Remove(pic); images.Remove(pic.Key); UpdatePictures(); }),
                    System.Windows.Controls.Dock.Right);
                row.Children.Add(Text(pic.Name));
                listing.Children.Add(row);
            }
        }
        void AddPicture(string name, byte[] data)
        {
            using var stream = new MemoryStream(data);
            _ = Decode(stream);
            var picture = new Picture(Guid.NewGuid().ToString("N"), name);
            pictures.Add(picture);
            images.Add(picture.Key, data);
            UpdatePictures();
        }
        var attachments = Stack(Text("题目图片", 14, bold: true),
            Row(Button("选择图片…", () => Try(() =>
            {
                var picker = new OpenFileDialog { Multiselect = true, Filter = "图片|*.png;*.jpg;*.jpeg;*.bmp;*.gif;*.tif;*.tiff;*.webp|所有文件|*.*" };
                if (picker.ShowDialog(dialog) != true) return;
                foreach (var path in picker.FileNames) AddPicture(Path.GetFileName(path), File.ReadAllBytes(path));
            })), Button("粘贴图片", () => Try(() =>
            {
                var image = Clipboard.GetImage() ?? throw new InvalidOperationException("剪贴板里没有图片。");
                var encoder = new PngBitmapEncoder();
                encoder.Frames.Add(BitmapFrame.Create(image));
                using var bytes = new MemoryStream();
                encoder.Save(bytes);
                AddPicture("剪贴板图片.png", bytes.ToArray());
            }))), new ScrollViewer { MaxHeight = 127, Content = listing, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        attachments.Margin = new Thickness(0, 12, 0, 0);
        kind.SelectionChanged += (_, _) => attachments.Visibility = kind.SelectedIndex == 0 ? Visibility.Visible : Visibility.Collapsed;
        attachments.Visibility = initial == 1 ? Visibility.Visible : Visibility.Collapsed;
        UpdatePictures();
        Dock(layout, Stack(Text("题型"), kind, Text("标题（可选）"), title, Text("题干")), System.Windows.Controls.Dock.Top);
        var actions = Row(Button("取消", dialog.Close), Button("保存题目", () => Try(() =>
        {
            var q = new Question(existing?.Id ?? Guid.NewGuid(), kind.SelectedIndex + 1, title.Text.Trim(),
                prompt.Text.Trim(), kind.SelectedIndex == 0 ? pictures.ToArray() : []);
            store.SaveQuestion(q, images);
            dialog.Close();
            ShowLibrary();
        }), true));
        actions.HorizontalAlignment = HorizontalAlignment.Right;
        Dock(layout, actions, System.Windows.Controls.Dock.Bottom);
        Dock(layout, attachments, System.Windows.Controls.Dock.Bottom);
        layout.Children.Add(prompt);
        dialog.Content = layout;
        dialog.ShowDialog();
    }

    private void SetupMock()
    {
        var first = store.Data.Questions.Where(q => q.Task == 1).ToList();
        var second = store.Data.Questions.Where(q => q.Task == 2).ToList();
        if (first.Count == 0 || second.Count == 0)
        {
            MessageBox.Show(this, "请先各保存一道小作文和大作文。", "60 分钟模考");
            return;
        }
        var dialog = Dialog("60 分钟模考", 530, 355);
        ComboBox Choices(List<Question> questions) => new() { ItemsSource = questions, DisplayMemberPath = "Name",
            SelectedIndex = 0, MinHeight = 36, Margin = new Thickness(0, 4, 0, 15) };
        var q1 = Choices(first);
        var q2 = Choices(second);
        dialog.Content = new Border { Padding = new Thickness(25), Child = Stack(
            Text("两道题共用 60 分钟", 22, bold: true), Text("小作文"), q1, Text("大作文"), q2,
            Row(Button("取消", dialog.Close), Button("开始模考", () =>
            {
                dialog.Close();
                Start([(Question)q1.SelectedItem, (Question)q2.SelectedItem]);
            }, true))) };
        dialog.ShowDialog();
    }

    private void Start(Question[] questions) => Try(() =>
    {
        store.Expire(DateTimeOffset.UtcNow);
        if (store.Active is { } active && !active.Parts.Select(p => p.Question.Id).SequenceEqual(questions.Select(q => q.Id)))
        {
            var choice = MessageBox.Show(this, "已有练习在计时。选「是」继续当前练习，选「否」交卷后开始新练习。",
                "Writing Desk", MessageBoxButton.YesNoCancel);
            if (choice == MessageBoxResult.Cancel) return;
            if (choice == MessageBoxResult.No) store.Finish(active, DateTimeOffset.UtcNow);
        }
        ShowPractice(store.Begin(questions, DateTimeOffset.UtcNow));
    });

    internal void ShowPractice(Practice practice)
    {
        shown = practice;
        var root = new DockPanel { Background = White };
        var top = new DockPanel { LastChildFill = true, Margin = new Thickness(19, 12, 12, 12) };
        clock = Text("", 22, Red, true);
        clock.Margin = new Thickness(7, 5, 16, 0);
        var tools = Row(clock);
        if (practice.Finished is null) tools.Children.Add(Button("Finish practice", () => Try(() =>
        {
            if (MessageBox.Show(this, "Your answers will be saved for review.", "Finish practice?",
                MessageBoxButton.OKCancel) != MessageBoxResult.OK) return;
            store.Finish(practice, DateTimeOffset.UtcNow);
            ShowPractice(practice);
        }), true));
        tools.Children.Add(Button("Full screen · F11", FullScreen));
        Dock(top, tools, System.Windows.Controls.Dock.Right);
        Dock(top, Button("‹  Library", ShowLibrary), System.Windows.Controls.Dock.Left);
        top.Children.Add(Text(practice.Finished is null ? "Academic Writing" : "Answer review", 23, bold: true));
        Dock(root, new Border { Child = top, BorderThickness = new Thickness(0, 0, 0, 2), BorderBrush = Red },
            System.Windows.Controls.Dock.Top);

        var tabs = Row();
        for (int i = 0; i < practice.Parts.Length; i++)
        {
            var index = i;
            tabs.Children.Add(Button($"Task {practice.Parts[i].Question.Task}", () => Try(() =>
            {
                practice.Selected = index;
                store.Save();
                ShowPractice(practice);
            }), practice.Selected == i));
        }
        tabs.Margin = new Thickness(17, 7, 0, 7);
        Dock(root, new Border { Child = tabs, Background = Paper, BorderThickness = new Thickness(0, 1, 0, 0), BorderBrush = Line },
            System.Windows.Controls.Dock.Bottom);
        var split = new Grid();
        split.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star), MinWidth = 290 });
        split.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(5) });
        split.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star), MinWidth = 330 });
        var part = practice.Parts[practice.Selected];
        var question = part.Question;
        var questionPanel = new DockPanel { Background = Paper };
        Dock(questionPanel, SectionHeading("Question"), System.Windows.Controls.Dock.Top);
        var reading = Stack(Text($"Task {question.Task}", 26, bold: true),
            Text($"{question.Minutes} min suggested  ·  {question.Minimum} words minimum", 13, Gray));
        reading.Margin = new Thickness(22, 22, 18, 22);
        if (question.Prompt.Length > 0)
        {
            var prompt = Text(question.Prompt, 17);
            prompt.LineHeight = 24;
            prompt.Margin = new Thickness(0, 17, 0, 15);
            reading.Children.Add(prompt);
        }
        foreach (var pic in question.Pictures)
        {
            try
            {
                using var stream = File.OpenRead(store.PicturePath(pic));
                var bitmap = Decode(stream);
                reading.Children.Add(Card(Stack(new Image { Source = bitmap, Stretch = Stretch.Uniform, MaxHeight = 410 },
                    Button("Enlarge image", () => Zoom(pic, bitmap)))));
            }
            catch (Exception) { reading.Children.Add(Text("Image unavailable", 13, Red)); }
        }
        questionPanel.Children.Add(new ScrollViewer { Content = reading, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        split.Children.Add(questionPanel);
        var grip = new GridSplitter { Background = Line, HorizontalAlignment = HorizontalAlignment.Stretch,
            VerticalAlignment = VerticalAlignment.Stretch, ResizeBehavior = GridResizeBehavior.PreviousAndNext };
        Grid.SetColumn(grip, 1);
        split.Children.Add(grip);

        var writing = new DockPanel();
        Dock(writing, SectionHeading("Your answer"), System.Windows.Controls.Dock.Top);
        var count = Text("", 14, Gray, true);
        void UpdateCount() => count.Text = $"{DeskStore.Count(part.Answer)} words  ·  {question.Minimum} minimum";
        UpdateCount();
        count.Margin = new Thickness(12);
        count.HorizontalAlignment = HorizontalAlignment.Right;
        var status = Text("Saved on this PC", 12, Gray);
        status.Margin = new Thickness(13, 13, 9, 8);
        var footer = new DockPanel();
        Dock(footer, status, System.Windows.Controls.Dock.Left);
        footer.Children.Add(count);
        Dock(writing, new Border { Child = footer, BorderBrush = Line, BorderThickness = new Thickness(0, 1, 0, 0) },
            System.Windows.Controls.Dock.Bottom);
        var answer = Editor(part.Answer, multiline: true);
        answer.IsReadOnly = practice.Finished is not null;
        answer.Padding = new Thickness(21, 19, 21, 19);
        answer.BorderThickness = new Thickness(0);
        System.Windows.Automation.AutomationProperties.SetName(answer, "Answer editor");
        answer.TextChanged += (_, _) =>
        {
            if (practice.Finished is not null) return;
            if (DateTimeOffset.UtcNow >= practice.Ends)
            {
                Dispatcher.InvokeAsync(() => Try(UpdateClock));
                return;
            }
            part.Answer = answer.Text;
            UpdateCount();
            try { store.Save(); status.Text = "Saved on this PC"; }
            catch (Exception) { status.Text = "Saving failed · Check local storage"; }
        };
        writing.Children.Add(answer);
        Grid.SetColumn(writing, 2);
        split.Children.Add(writing);
        root.Children.Add(split);
        Content = root;
        UpdateClock();
    }

    private static Border SectionHeading(string text) => new()
    {
        Child = Text(text, 14, Red, true), Background = White, BorderBrush = Line,
        BorderThickness = new Thickness(0, 0, 0, 1), Padding = new Thickness(19, 13, 0, 13)
    };

    private void UpdateClock()
    {
        var now = DateTimeOffset.UtcNow;
        if (store.Expire(now))
        {
            if (shown is { } visible) ShowPractice(visible); else ShowLibrary();
            return;
        }
        if (shown is not { } practice || clock is null) return;
        var seconds = Math.Max(0, (int)Math.Ceiling((practice.Ends - now).TotalSeconds));
        clock.Text = practice.Finished is null ? $"{seconds / 60:00}:{seconds % 60:00}" : practice.Expired ? "Time is up" : "Submitted";
        clock.Background = seconds <= 300 && practice.Finished is null ? Pink : White;
    }

    private void FullScreen()
    {
        full = !full;
        WindowState = WindowState.Normal;
        WindowStyle = full ? WindowStyle.None : WindowStyle.SingleBorderWindow;
        if (full) WindowState = WindowState.Maximized;
    }

    private void Zoom(Picture pic, BitmapSource bitmap)
    {
        var dialog = Dialog(pic.Name, 860, 660);
        var layout = new DockPanel { Margin = new Thickness(15) };
        var image = new Image { Source = bitmap, Stretch = Stretch.Uniform };
        var scroll = new ScrollViewer { Content = image, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto,
            VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        void Scale(double scale)
        {
            double availableWidth = Math.Max(1, scroll.ViewportWidth - 16);
            double availableHeight = Math.Max(1, scroll.ViewportHeight - 16);
            var fit = Math.Min(availableWidth / bitmap.PixelWidth, availableHeight / bitmap.PixelHeight);
            image.Width = bitmap.PixelWidth * fit * scale;
            image.Height = bitmap.PixelHeight * fit * scale;
        }
        Dock(layout, Row(Button("Fit", () => Scale(1)), Button("150%", () => Scale(1.5)), Button("200%", () => Scale(2)),
            Button("300%", () => Scale(3)), Button("Done", dialog.Close, true)), System.Windows.Controls.Dock.Top);
        layout.Children.Add(scroll);
        dialog.Content = layout;
        dialog.Loaded += (_, _) => Scale(1);
        dialog.ShowDialog();
    }
}
