using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace WritingDesk;

internal static class Program
{
    [STAThread]
    public static int Main(string[] args)
    {
        if (args.Length == 2 && args[0] == "--smoke-test") return SmokeTest(args[1]);
        using var instance = new Mutex(true, @"Local\WritingDesk-Application", out bool first);
        if (!first)
        {
            MessageBox.Show("Writing Desk 已在运行。", "Writing Desk");
            return 0;
        }
        try
        {
            var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WritingDesk");
            return new Application().Run(new DeskWindow(new DeskStore(folder)));
        }
        catch (Exception ex)
        {
            MessageBox.Show(ex.Message, "Writing Desk", MessageBoxButton.OK, MessageBoxImage.Error);
            return 1;
        }
    }

    private static int SmokeTest(string report)
    {
        var folder = Path.Combine(Path.GetTempPath(), "WritingDesk-test-" + Guid.NewGuid().ToString("N"));
        try
        {
            void Assert(bool ok, string detail)
            {
                if (!ok) throw new InvalidOperationException(detail);
            }

            var store = new DeskStore(folder);
            var bitmap = BitmapSource.Create(2, 2, 96, 96, PixelFormats.Bgra32, null, new byte[16], 8);
            var encoder = new PngBitmapEncoder();
            encoder.Frames.Add(BitmapFrame.Create(bitmap));
            using var stream = new MemoryStream();
            encoder.Save(stream);
            var pic = new Picture(Guid.NewGuid().ToString("N"), "Chart.png");
            var q1 = new Question(Guid.NewGuid(), 1, "Chart", "", [pic]);
            var q2 = new Question(Guid.NewGuid(), 2, "Essay", "Should cities build more parks?", []);
            store.SaveQuestion(q1, new Dictionary<string, byte[]> { [pic.Key] = stream.ToArray() });
            store.SaveQuestion(q2, new Dictionary<string, byte[]>());

            var reopened = new DeskStore(folder);
            Assert(reopened.Data.Questions.Count == 2, "Questions did not reopen.");
            using (var copied = File.OpenRead(reopened.PicturePath(pic)))
                Assert(DeskWindow.Decode(copied).PixelWidth == 2, "Saved picture did not decode.");
            var now = DateTimeOffset.UtcNow;
            var one = reopened.Begin([q1], now);
            Assert(one.Ends - now == TimeSpan.FromMinutes(20), "Task 1 deadline");
            reopened.Finish(one, now);
            var two = reopened.Begin([q2], now);
            Assert(two.Ends - now == TimeSpan.FromMinutes(40), "Task 2 deadline");
            reopened.Finish(two, now);
            var mock = reopened.Begin([q1, q2], now);
            Assert(mock.Ends - now == TimeSpan.FromMinutes(60), "Mock deadline");
            mock.Parts[0].Answer = "Cycling rose.";
            mock.Parts[1].Answer = "Well-designed parks benefit residents.";
            mock.Selected = 1;
            reopened.Save();
            var resumed = new DeskStore(folder);
            Assert(resumed.Active?.Selected == 1 && resumed.Active.Parts[0].Answer == "Cycling rose."
                && DeskStore.Count(resumed.Active.Parts[1].Answer) == 4, "Drafts or word count");

            var application = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            var window = new DeskWindow(resumed);
            window.Show();
            window.ShowPractice(resumed.Active!);
            window.UpdateLayout();
            window.Dispatcher.Invoke(() => { }, DispatcherPriority.ApplicationIdle);
            Assert(window.IsVisible && window.Content is not null, "WPF practice window did not open.");
            Assert(resumed.Expire(now.AddHours(1)), "Deadline did not close practice.");
            window.ShowPractice(resumed.Data.Practices[0]);
            window.UpdateLayout();
            window.Close();
            application.Shutdown();
            Assert(new DeskStore(folder).Data.Practices[0].Expired, "Expired attempt did not persist.");
            File.WriteAllText(report, "Passed Windows launch, saved questions and images, 20/40/60-minute timers, word count, draft recovery, and deadline submission.");
            return 0;
        }
        catch (Exception ex)
        {
            File.WriteAllText(report, ex.ToString());
            return 1;
        }
        finally
        {
            try { Directory.Delete(folder, recursive: true); } catch (IOException) { }
        }
    }
}
