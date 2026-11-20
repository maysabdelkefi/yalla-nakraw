namespace StudyApp.Api.Models;

public enum PlannedStatus
{
    Pending = 0,
    Completed = 1,
    Cancelled = 2
}

public class PlannedSession
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public User? User { get; set; }
    public int? SubjectId { get; set; }
    public Subject? Subject { get; set; }
    public string Title { get; set; } = string.Empty;
    public DateTime ScheduledFor { get; set; }
    public int TargetMinutes { get; set; } = 30;
    public PlannedStatus Status { get; set; } = PlannedStatus.Pending;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}