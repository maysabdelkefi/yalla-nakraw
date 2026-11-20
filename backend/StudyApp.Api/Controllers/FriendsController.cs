using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/friends")]
[Authorize]
public class FriendsController : ControllerBase
{
    private readonly AppDbContext _db;
    public FriendsController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub")!);

    private Task<List<int>> FriendIds() =>
        _db.Friendships.AsNoTracking()
            .Where(f => f.Status == FriendStatus.Accepted
                        && (f.RequesterId == UserId || f.AddresseeId == UserId))
            .Select(f => f.RequesterId == UserId ? f.AddresseeId : f.RequesterId)
            .ToListAsync();

    private Task<Friendship?> Between(int otherId) =>
        _db.Friendships.FirstOrDefaultAsync(f =>
            (f.RequesterId == UserId && f.AddresseeId == otherId) ||
            (f.RequesterId == otherId && f.AddresseeId == UserId));

    // Mes amis, avec leur temps d'étude de la semaine
    [HttpGet]
    public async Task<IActionResult> List()
    {
        var ids = await FriendIds();
        var now = DateTime.UtcNow;
        var weekStart = now.Date.AddDays(-(((int)now.DayOfWeek + 6) % 7));

        var users = await _db.Users.AsNoTracking()
            .Where(u => ids.Contains(u.Id))
            .Select(u => new { u.Id, u.Username, u.FirstName, u.LastName })
            .ToListAsync();

        var sums = await _db.StudySessions.AsNoTracking()
            .Where(s => ids.Contains(s.UserId)
                        && s.Status == SessionStatus.Completed && s.IsValid)
            .GroupBy(s => s.UserId)
            .Select(g => new
            {
                UserId = g.Key,
                Total = g.Sum(x => x.DurationSeconds),
                Week = g.Sum(x => x.StartedAt >= weekStart ? x.DurationSeconds : 0)
            })
            .ToListAsync();
        var byUser = sums.ToDictionary(x => x.UserId);

        return Ok(users
            .Select(u => new
            {
                userId = u.Id,
                username = u.Username,
                firstName = u.FirstName,
                lastName = u.LastName,
                weekSeconds = byUser.TryGetValue(u.Id, out var s) ? s.Week : 0,
                totalSeconds = byUser.TryGetValue(u.Id, out var t) ? t.Total : 0
            })
            .OrderByDescending(x => x.weekSeconds));
    }

    // Invitations reçues en attente
    [HttpGet("requests")]
    public async Task<IActionResult> Requests()
    {
        var list = await _db.Friendships.AsNoTracking()
            .Include(f => f.Requester)
            .Where(f => f.AddresseeId == UserId && f.Status == FriendStatus.Pending)
            .OrderByDescending(f => f.CreatedAt)
            .Select(f => new
            {
                id = f.Id,
                userId = f.RequesterId,
                username = f.Requester!.Username
            })
            .ToListAsync();
        return Ok(list);
    }

    // Recherche par pseudo
    [HttpGet("search")]
    public async Task<IActionResult> Search([FromQuery] string q = "")
    {
        q = q.Trim().ToLower();
        if (q.Length < 2) return Ok(Array.Empty<object>());

        var users = await _db.Users.AsNoTracking()
            .Where(u => u.Id != UserId && u.Username.ToLower().Contains(q))
            .OrderBy(u => u.Username)
            .Take(20)
            .Select(u => new { u.Id, u.Username, u.FirstName, u.LastName })
            .ToListAsync();

        var rels = await _db.Friendships.AsNoTracking()
            .Where(f => f.RequesterId == UserId || f.AddresseeId == UserId)
            .ToListAsync();

        string Rel(int otherId)
        {
            var f = rels.FirstOrDefault(x => x.RequesterId == otherId || x.AddresseeId == otherId);
            if (f is null) return "none";
            if (f.Status == FriendStatus.Accepted) return "friend";
            return f.RequesterId == UserId ? "sent" : "received";
        }

        return Ok(users.Select(u => new
        {
            userId = u.Id,
            username = u.Username,
            firstName = u.FirstName,
            lastName = u.LastName,
            relation = Rel(u.Id)
        }));
    }

    [HttpPost("invite")]
    public async Task<IActionResult> Invite(InviteRequest req)
    {
        var username = req.Username.Trim();
        var target = await _db.Users.FirstOrDefaultAsync(u => u.Username == username);
        if (target is null) return NotFound(new { message = "Utilisateur introuvable." });
        if (target.Id == UserId)
            return BadRequest(new { message = "Tu ne peux pas t'inviter toi-même." });

        var existing = await Between(target.Id);
        if (existing is not null)
        {
            if (existing.Status == FriendStatus.Accepted)
                return Conflict(new { message = "Vous êtes déjà amis." });

            // Il m'avait déjà invitée : j'accepte directement
            if (existing.RequesterId == target.Id)
            {
                existing.Status = FriendStatus.Accepted;
                await _db.SaveChangesAsync();
                return Ok(new { message = "Vous êtes maintenant amis." });
            }
            return Conflict(new { message = "Invitation déjà envoyée." });
        }

        _db.Friendships.Add(new Friendship
        {
            RequesterId = UserId,
            AddresseeId = target.Id,
            Status = FriendStatus.Pending
        });
        await _db.SaveChangesAsync();
        return Ok(new { message = "Invitation envoyée." });
    }

    [HttpPost("{id:int}/accept")]
    public async Task<IActionResult> Accept(int id)
    {
        var f = await _db.Friendships.FirstOrDefaultAsync(x =>
            x.Id == id && x.AddresseeId == UserId && x.Status == FriendStatus.Pending);
        if (f is null) return NotFound();
        f.Status = FriendStatus.Accepted;
        await _db.SaveChangesAsync();
        return Ok();
    }

    [HttpPost("{id:int}/decline")]
    public async Task<IActionResult> Decline(int id)
    {
        var f = await _db.Friendships.FirstOrDefaultAsync(x =>
            x.Id == id && x.AddresseeId == UserId && x.Status == FriendStatus.Pending);
        if (f is null) return NotFound();
        _db.Friendships.Remove(f);
        await _db.SaveChangesAsync();
        return NoContent();
    }

    // Retirer un ami (ou annuler une invitation envoyée)
    [HttpDelete("{userId:int}")]
    public async Task<IActionResult> Remove(int userId)
    {
        var f = await Between(userId);
        if (f is null) return NotFound();
        _db.Friendships.Remove(f);
        await _db.SaveChangesAsync();
        return NoContent();
    }

    // Fil d'activité : séances valides des amis (14 derniers jours)
    [HttpGet("feed")]
    public async Task<IActionResult> Feed()
    {
        var ids = await FriendIds();
        var since = DateTime.UtcNow.AddDays(-14);

        var rows = await _db.StudySessions.AsNoTracking()
            .Include(s => s.Subject)
            .Include(s => s.User)
            .Where(s => ids.Contains(s.UserId)
                        && s.Status == SessionStatus.Completed
                        && s.IsValid
                        && s.StartedAt >= since)
            .OrderByDescending(s => s.StartedAt)
            .Take(30)
            .ToListAsync();

        var sids = rows.Select(r => r.Id).ToList();
        var reacts = await _db.SessionReactions.AsNoTracking()
            .Where(r => sids.Contains(r.SessionId))
            .ToListAsync();

        return Ok(rows.Select(s => new
        {
            id = s.Id,
            username = s.User!.Username,
            subjectName = s.Subject?.Name,
            subjectColor = s.Subject?.Color,
            mode = (int)s.Mode,
            durationSeconds = s.DurationSeconds,
            startedAt = s.StartedAt,
            reactions = reacts.Count(r => r.SessionId == s.Id),
            reactedByMe = reacts.Any(r => r.SessionId == s.Id && r.UserId == UserId)
        }));
    }

    // Réaction 👏 (on/off) sur la séance d'un ami
    [HttpPost("feed/{sessionId:int}/react")]
    public async Task<IActionResult> React(int sessionId)
    {
        var s = await _db.StudySessions.AsNoTracking().FirstOrDefaultAsync(x => x.Id == sessionId);
        if (s is null) return NotFound();

        var ids = await FriendIds();
        if (!ids.Contains(s.UserId))
            return BadRequest(new { message = "Tu ne peux réagir qu'aux séances de tes amis." });

        var existing = await _db.SessionReactions
            .FirstOrDefaultAsync(r => r.SessionId == sessionId && r.UserId == UserId);
        if (existing is null)
            _db.SessionReactions.Add(new SessionReaction { SessionId = sessionId, UserId = UserId });
        else
            _db.SessionReactions.Remove(existing);
        await _db.SaveChangesAsync();

        var count = await _db.SessionReactions.CountAsync(r => r.SessionId == sessionId);
        return Ok(new { reactions = count, reactedByMe = existing is null });
    }
}