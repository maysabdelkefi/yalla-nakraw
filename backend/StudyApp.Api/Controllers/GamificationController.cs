using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Models;
using StudyApp.Api.Services;

namespace StudyApp.Api.Controllers;

[ApiController]
[Authorize]
public class GamificationController : ControllerBase
{
    private readonly AppDbContext _db;
    private readonly GamificationService _gami;

    public GamificationController(AppDbContext db, GamificationService gami)
    {
        _db = db;
        _gami = gami;
    }

    private int UserId => int.Parse(User.FindFirstValue("sub")!);

    [HttpGet("api/gamification/me")]
    public async Task<IActionResult> Me() => Ok(await _gami.Summary(UserId));

    // Classement de la semaine en cours (depuis lundi 00:00 UTC), séances valides
    [HttpGet("api/leaderboard/weekly")]
    public async Task<IActionResult> Weekly()
    {
        var now = DateTime.UtcNow;
        var start = now.Date.AddDays(-(((int)now.DayOfWeek + 6) % 7));

        var rows = await _db.StudySessions.AsNoTracking()
            .Where(s => s.Status == SessionStatus.Completed
                        && s.IsValid
                        && s.StartedAt >= start)
            .GroupBy(s => s.UserId)
            .Select(g => new { UserId = g.Key, Seconds = g.Sum(x => x.DurationSeconds) })
            .OrderByDescending(x => x.Seconds)
            .Take(20)
            .ToListAsync();

        var ids = rows.Select(r => r.UserId).ToList();
        var names = await _db.Users.AsNoTracking()
            .Where(u => ids.Contains(u.Id))
            .ToDictionaryAsync(u => u.Id, u => u.Username);

        var result = rows.Select((r, i) => new
        {
            rank = i + 1,
            username = names.GetValueOrDefault(r.UserId, "?"),
            seconds = r.Seconds,
            isMe = r.UserId == UserId
        });
        return Ok(result);
    }
}