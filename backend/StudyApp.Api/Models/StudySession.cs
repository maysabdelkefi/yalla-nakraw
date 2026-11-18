namespace StudyApp.Api.Models;

public enum SessionMode { Focus = 0, Pomodoro = 1, Stopwatch = 2 }
public enum SessionStatus { Running = 0, Paused = 1, Completed = 2, Cancelled = 3 }

public class StudySession
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public int? SubjectId { get; set; }

    public SessionMode Mode { get; set; }
    public SessionStatus Status { get; set; }

    public int? TargetSeconds { get; set; }
    public DateTime StartedAt { get; set; }
    public DateTime? PausedAt { get; set; }
    public DateTime? EndedAt { get; set; }
    public int PausedSeconds { get; set; }
    public int DurationSeconds { get; set; }
    public bool IsValid { get; set; }

    public User? User { get; set; }
    public Subject? Subject { get; set; }
}