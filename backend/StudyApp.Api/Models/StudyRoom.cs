namespace StudyApp.Api.Models;

public class StudyRoom
{
    public int Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Code { get; set; } = string.Empty; // Code unique à 6 caractères
    public int CreatedById { get; set; }
    public User? CreatedBy { get; set; }
    public int? SubjectId { get; set; }
    public Subject? Subject { get; set; }
    public int MaxMembers { get; set; } = 10;
    public bool IsPrivate { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public List<RoomParticipant> Participants { get; set; } = new();
    public List<RoomMessage> Messages { get; set; } = new();
}

public class RoomParticipant
{
    public int Id { get; set; }
    public int RoomId { get; set; }
    public StudyRoom? Room { get; set; }
    public int UserId { get; set; }
    public User? User { get; set; }
    public DateTime JoinedAt { get; set; } = DateTime.UtcNow;
}

public class RoomMessage
{
    public int Id { get; set; }
    public int RoomId { get; set; }
    public int UserId { get; set; }
    public User? User { get; set; }
    public string Content { get; set; } = string.Empty;
    public DateTime SentAt { get; set; } = DateTime.UtcNow;
}