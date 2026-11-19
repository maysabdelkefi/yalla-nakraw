using System.ComponentModel.DataAnnotations;
using StudyApp.Api.Models;

namespace StudyApp.Api.Dtos;

public class StartSessionRequest
{
    public SessionMode Mode { get; set; }
    public int? SubjectId { get; set; }
    [Range(60, 43200)] public int? TargetSeconds { get; set; }
}

public class SessionResponse
{
    public string? SubjectName { get; set; }
    public string? SubjectColor { get; set; }
    public int Id { get; set; }
    public SessionMode Mode { get; set; }
    public SessionStatus Status { get; set; }
    public int? SubjectId { get; set; }
    public int? TargetSeconds { get; set; }
    public DateTime StartedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public int ElapsedSeconds { get; set; }
    public bool IsValid { get; set; }
}