using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Services;

public class GamificationService
{
    private const int StreakMinSeconds = 600; // 10 min par jour (RG05)
    private readonly AppDbContext _db;
    public GamificationService(AppDbContext db) => _db = db;

    // XP nécessaire pour atteindre un niveau : 0, 100, 300, 600, 1000...
    private static int Need(int level) => 50 * level * (level - 1);

    private static (int level, int start, int next) LevelOf(int xp)
    {
        var level = 1;
        while (xp >= Need(level + 1)) level++;
        return (level, Need(level), Need(level + 1));
    }

    private async Task<Dictionary<AchievementMetric, int>> Metrics(int userId)
    {
        var user = await _db.Users.AsNoTracking().FirstAsync(u => u.Id == userId);
        TimeZoneInfo tz;
        try { tz = TimeZoneInfo.FindSystemTimeZoneById(user.TimeZone); }
        catch { tz = TimeZoneInfo.Utc; }

        var raw = await _db.StudySessions.AsNoTracking()
            .Where(s => s.UserId == userId
                        && s.Status == SessionStatus.Completed
                        && s.IsValid)
            .Select(s => new { s.StartedAt, s.DurationSeconds })
            .ToListAsync();

        var sessions = raw.Select(s => new
        {
            Local = TimeZoneInfo.ConvertTimeFromUtc(
                DateTime.SpecifyKind(s.StartedAt, DateTimeKind.Utc), tz),
            s.DurationSeconds
        }).ToList();

        var night = sessions.Count(s => s.Local.Hour >= 22 || s.Local.Hour < 5);

        var goodDays = sessions
            .GroupBy(s => DateOnly.FromDateTime(s.Local))
            .Where(g => g.Sum(x => x.DurationSeconds) >= StreakMinSeconds)
            .Select(g => g.Key)
            .OrderBy(d => d)
            .ToList();

        int best = 0, run = 0;
        DateOnly? prev = null;
        foreach (var d in goodDays)
        {
            run = (prev != null && d == prev.Value.AddDays(1)) ? run + 1 : 1;
            best = Math.Max(best, run);
            prev = d;
        }

        return new Dictionary<AchievementMetric, int>
        {
            [AchievementMetric.SessionCount] = sessions.Count,
            [AchievementMetric.TotalSeconds] = sessions.Sum(s => s.DurationSeconds),
            [AchievementMetric.NightSessions] = night,
            [AchievementMetric.BestStreakDays] = best
        };
    }

    // Débloque les badges mérités et renvoie les nouveaux
    public async Task<List<BadgeInfo>> CheckAndAward(int userId)
    {
        var metrics = await Metrics(userId);
        var all = await _db.Achievements.AsNoTracking().ToListAsync();
        var owned = await _db.UserAchievements
            .Where(u => u.UserId == userId)
            .Select(u => u.AchievementId)
            .ToListAsync();

        var fresh = new List<BadgeInfo>();
        foreach (var a in all.Where(a => !owned.Contains(a.Id)))
        {
            if (metrics[a.Metric] < a.Threshold) continue;
            _db.UserAchievements.Add(new UserAchievement
            {
                UserId = userId,
                AchievementId = a.Id,
                UnlockedAt = DateTime.UtcNow
            });
            fresh.Add(new BadgeInfo
            {
                Code = a.Code, Name = a.Name, Description = a.Description,
                Icon = a.Icon, XpReward = a.XpReward
            });
        }
        if (fresh.Count > 0) await _db.SaveChangesAsync();
        return fresh;
    }

    public async Task<object> Summary(int userId)
    {
        await CheckAndAward(userId); // rattrape les badges des anciennes séances

        var metrics = await Metrics(userId);
        var all = await _db.Achievements.AsNoTracking().OrderBy(a => a.Id).ToListAsync();
        var unlocked = await _db.UserAchievements.AsNoTracking()
            .Where(u => u.UserId == userId)
            .ToDictionaryAsync(u => u.AchievementId, u => u.UnlockedAt);

        var bonus = all.Where(a => unlocked.ContainsKey(a.Id)).Sum(a => a.XpReward);
        var xp = metrics[AchievementMetric.TotalSeconds] / 60 + bonus;
        var (level, start, next) = LevelOf(xp);

        return new
        {
            xp,
            level,
            levelStartXp = start,
            nextLevelXp = next,
            totalSeconds = metrics[AchievementMetric.TotalSeconds],
            badges = all.Select(a => new
            {
                code = a.Code,
                name = a.Name,
                description = a.Description,
                icon = a.Icon,
                xpReward = a.XpReward,
                threshold = a.Threshold,
                progress = Math.Min(metrics[a.Metric], a.Threshold),
                unlocked = unlocked.ContainsKey(a.Id),
                unlockedAt = unlocked.TryGetValue(a.Id, out var t) ? (DateTime?)t : null
            })
        };
    }
}