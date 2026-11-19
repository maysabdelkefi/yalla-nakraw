namespace StudyApp.Api.Models;

public enum ChallengeType
{
    TimeGoal = 0,
    RankingBattle = 1,
    SpeedRace = 2,       // à venir
    StreakChallenge = 3  // à venir
}

public class Challenge
{
    public int Id { get; set; }
    public int CreatorId { get; set; }
    public string Name { get; set; } = "";
    public ChallengeType Type { get; set; }
    public int? TargetSeconds { get; set; }
    public DateTime StartDate { get; set; }
    public DateTime EndDate { get; set; }
    public string Code { get; set; } = "";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public User? Creator { get; set; }
    public List<ChallengeParticipant> Participants { get; set; } = new();
}

public class ChallengeParticipant
{
    public int Id { get; set; }
    public int ChallengeId { get; set; }
    public int UserId { get; set; }
    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;

    public Challenge? Challenge { get; set; }
    public User? User { get; set; }
}