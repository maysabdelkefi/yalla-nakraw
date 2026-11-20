namespace StudyApp.Api.Models;

public enum FriendStatus { Pending = 0, Accepted = 1 }

public class Friendship
{
    public int Id { get; set; }
    public int RequesterId { get; set; }
    public int AddresseeId { get; set; }
    public FriendStatus Status { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;

    public User? Requester { get; set; }
    public User? Addressee { get; set; }
}

public class SessionReaction
{
    public int Id { get; set; }
    public int SessionId { get; set; }
    public int UserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
}