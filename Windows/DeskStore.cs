using System.IO;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Windows.Media.Imaging;

namespace WritingDesk;

public record Picture(string Key, string Name);
public record Question(Guid Id, int Task, string Title, string Prompt, Picture[] Pictures)
{
    public int Minutes => Task == 1 ? 20 : 40;
    public int Minimum => Task == 1 ? 150 : 250;
    public string Name => Title.Length > 0 ? Title : Prompt.Length > 0
        ? Prompt.Split('\n')[0] : Pictures.FirstOrDefault()?.Name ?? $"Task {Task}";
}

public class Part(Question question)
{
    public Question Question { get; init; } = question;
    public string Answer { get; set; } = "";
}

public class Practice
{
    public Part[] Parts { get; init; } = [];
    public int Selected { get; set; }
    public DateTimeOffset Started { get; init; }
    public DateTimeOffset Ends { get; init; }
    public DateTimeOffset? Finished { get; set; }
    public bool Expired { get; set; }
}

public class Library
{
    public List<Question> Questions { get; init; } = [];
    public List<Practice> Practices { get; init; } = [];
}

public class DeskStore
{
    private readonly string folder;
    private readonly string file;
    public Library Data { get; }
    public Practice? Active => Data.Practices.FirstOrDefault(p => p.Finished is null);
    private static readonly Regex Words = new(
        @"\p{N}+(?:[.,]\p{N}+)+|[\p{L}\p{N}][\p{L}\p{M}\p{N}]*(?:['’‐‑-][\p{L}\p{N}][\p{L}\p{M}\p{N}]*)*");
    public static int Count(string value) => Words.Count(value);

    public DeskStore(string folder)
    {
        this.folder = folder;
        Directory.CreateDirectory(folder);
        file = Path.Combine(folder, "library.json");
        Data = File.Exists(file)
            ? JsonSerializer.Deserialize<Library>(File.ReadAllText(file)) ?? throw new IOException("题库文件为空。")
            : new();
        Expire(DateTimeOffset.UtcNow);
    }

    public void Save()
    {
        var staged = file + ".tmp";
        File.WriteAllText(staged, JsonSerializer.Serialize(Data));
        File.Move(staged, file, overwrite: true);
    }

    public void SaveQuestion(Question question, IReadOnlyDictionary<string, byte[]> images)
    {
        if (question.Task is not (1 or 2) || (question.Prompt.Length == 0 && question.Pictures.Length == 0)
            || question.Task == 2 && (question.Prompt.Length == 0 || question.Pictures.Length != 0))
            throw new ArgumentException("请输入题干，或为小作文添加图片。");

        var previous = Data.Questions.ToArray();
        var copied = new List<string>();
        try
        {
            Directory.CreateDirectory(Path.Combine(folder, "Pictures"));
            foreach (var picture in question.Pictures.Where(p => images.ContainsKey(p.Key)))
            {
                string path = PicturePath(picture);
                File.WriteAllBytes(path + ".tmp", images[picture.Key]);
                File.Move(path + ".tmp", path);
                copied.Add(path);
            }
            Data.Questions.RemoveAll(q => q.Id == question.Id);
            Data.Questions.Insert(0, question);
            Save();
        }
        catch
        {
            Data.Questions.Clear();
            Data.Questions.AddRange(previous);
            foreach (var path in copied) File.Delete(path);
            throw;
        }
    }

    public string PicturePath(Picture picture)
    {
        if (!Guid.TryParseExact(picture.Key, "N", out _)) throw new IOException("图片路径无效。");
        return Path.Combine(folder, "Pictures", picture.Key);
    }

    public static BitmapImage Decode(Stream stream)
    {
        var image = new BitmapImage();
        image.BeginInit();
        image.CacheOption = BitmapCacheOption.OnLoad;
        image.StreamSource = stream;
        image.EndInit();
        image.Freeze();
        return image;
    }

    public Practice Begin(Question[] questions, DateTimeOffset now)
    {
        Expire(now);
        if (Active is not null) return Active;
        if (questions.Length != 1 && !questions.Select(q => q.Task).SequenceEqual(new[] { 1, 2 }))
            throw new ArgumentException("请选择要练习的题目。");
        var practice = new Practice
        {
            Parts = questions.Select(q => new Part(q)).ToArray(), Started = now,
            Ends = now.AddMinutes(questions.Sum(q => q.Minutes))
        };
        Data.Practices.Insert(0, practice);
        try { Save(); }
        catch { Data.Practices.Remove(practice); throw; }
        return practice;
    }

    public bool Expire(DateTimeOffset now)
    {
        if (Active is not { } practice || now < practice.Ends) return false;
        Finish(practice, now);
        return true;
    }

    public void Finish(Practice practice, DateTimeOffset now)
    {
        if (practice.Finished is not null) return;
        practice.Expired = now >= practice.Ends;
        practice.Finished = practice.Expired ? practice.Ends : now;
        Save();
    }
}
