namespace StudyApp.Api.Models;

public enum AchievementMetric
{
    SessionCount = 0,    // nombre de séances valides
    TotalSeconds = 1,    // temps total d'étude (secondes)
    NightSessions = 2,   // séances commencées entre 22h et 5h
    BestStreakDays = 3   // meilleure série de jours consécutifs
}

public class Achievement
{
    public int Id { get; set; }
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public string Description { get; set; } = "";
    public string Icon { get; set; } = "🏅";
    public AchievementMetric Metric { get; set; }
    public int Threshold { get; set; }
    public int XpReward { get; set; }
}

public class UserAchievement
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public int AchievementId { get; set; }
    public DateTime UnlockedAt { get; set; } = DateTime.UtcNow;

    public User? User { get; set; }
    public Achievement? Achievement { get; set; }
}