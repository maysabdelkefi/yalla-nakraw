using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Models;

namespace StudyApp.Api.Hubs;

[Authorize]
public class StudyRoomHub : Hub
{
    private readonly AppDbContext _db;

    public StudyRoomHub(AppDbContext db) => _db = db;

    private int UserId => int.Parse(Context.User?.FindFirstValue(ClaimTypes.NameIdentifier) 
                                   ?? Context.User?.FindFirstValue("sub") ?? "0");
    private string Username => Context.User?.FindFirstValue(ClaimTypes.Name) 
                               ?? Context.User?.FindFirstValue("username") ?? "Étudiant";

    public async Task JoinRoom(int roomId)
    {
        var groupName = $"room_{roomId}";
        await Groups.AddToGroupAsync(Context.ConnectionId, groupName);

        // Notifier les autres participants
        await Clients.OthersInGroup(groupName).SendAsync("UserJoined", new {
            userId = UserId,
            username = Username
        });
    }

    public async Task LeaveRoom(int roomId)
    {
        var groupName = $"room_{roomId}";
        await Groups.RemoveFromGroupAsync(Context.ConnectionId, groupName);

        await Clients.OthersInGroup(groupName).SendAsync("UserLeft", new {
            userId = UserId,
            username = Username
        });
    }

    public async Task SendMessage(int roomId, string text)
    {
        if (string.IsNullOrWhiteSpace(text)) return;

        var user = await _db.Users.FindAsync(UserId);
        if (user == null) return;

        var msg = new RoomMessage
        {
            RoomId = roomId,
            UserId = UserId,
            Content = text.Trim(),
            SentAt = DateTime.UtcNow
        };

        _db.RoomMessages.Add(msg);
        await _db.SaveChangesAsync();

        var groupName = $"room_{roomId}";
        await Clients.Group(groupName).SendAsync("ReceiveMessage", new {
            id = msg.Id,
            roomId = msg.RoomId,
            userId = user.Id,
            username = user.Username,
            content = msg.Content,
            sentAt = msg.SentAt
        });
    }
}