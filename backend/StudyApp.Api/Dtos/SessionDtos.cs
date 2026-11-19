using System.ComponentModel.DataAnnotations;
using StudyApp.Api.Models;

namespace StudyApp.Api.Dtos;

public class StartSessionRequest
{
    public SessionMode Mode { get; set; }
    public int? SubjectId { get; set; }
    [Range(60, 43200)] public int? TargetSeconds { get; set; }
}

public class BadgeInfo
{
    public string Code { get; set; } = "";
    public string Name { get; set; } = "";
    public string Description { get; set; } = "";
    public string Icon { get; set; } = "";
    public int XpReward { get; set; }
}

public class SessionResponse
{
    public int Id { get; set; }
    public SessionMode Mode { get; set; }
    public SessionStatus Status { get; set; }
    public int? SubjectId { get; set; }
    public string? SubjectName { get; set; }
    public string? SubjectColor { get; set; }
    public int? TargetSeconds { get; set; }
    public DateTime StartedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public int ElapsedSeconds { get; set; }
    public bool IsValid { get; set; }
    public List<BadgeInfo> NewBadges { get; set; } = new();
}