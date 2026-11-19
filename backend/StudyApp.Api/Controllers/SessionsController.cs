using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/sessions")]
[Authorize]
public class SessionsController : ControllerBase
{
    private const int MinValidSeconds = 60;   // RG01 : en dessous, séance non validée
    private const int MaxSessionSeconds = 12 * 3600;

    private readonly AppDbContext _db;
    public SessionsController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub")!);       
    // Séance active (Running ou Paused) de l'utilisateur
    private Task<StudySession?> GetActive() =>
        _db.StudySessions.FirstOrDefaultAsync(s =>
            s.UserId == UserId &&
            (s.Status == SessionStatus.Running || s.Status == SessionStatus.Paused));

    // Temps écoulé calculé par le serveur
    private static int Elapsed(StudySession s, DateTime now)
    {
        var end = s.EndedAt ?? (s.Status == SessionStatus.Paused ? s.PausedAt!.Value : now);
        var seconds = (int)(end - s.StartedAt).TotalSeconds - s.PausedSeconds;
        return Math.Max(0, seconds);
    }

    private static SessionResponse ToDto(StudySession s, DateTime now) => new()
    {
        Id = s.Id,
        Mode = s.Mode,
        Status = s.Status,
        SubjectId = s.SubjectId,
        SubjectName = s.Subject?.Name,
        SubjectColor = s.Subject?.Color,
        TargetSeconds = s.TargetSeconds,
        StartedAt = s.StartedAt,
        EndedAt = s.EndedAt,
        ElapsedSeconds = s.Status == SessionStatus.Completed ? s.DurationSeconds : Elapsed(s, now),
        IsValid = s.IsValid
    };

    [HttpPost("start")]
    public async Task<ActionResult<SessionResponse>> Start(StartSessionRequest req)
    {
        // RG03 : pas de sessions simultanées
                if (req.SubjectId is not null &&
            !await _db.Subjects.AnyAsync(x => x.Id == req.SubjectId && x.UserId == UserId))
            return BadRequest(new { message = "Matière introuvable." });

        var now = DateTime.UtcNow;
        var session = new StudySession
        {
            UserId = UserId,
            SubjectId = req.SubjectId,
            Mode = req.Mode,
            Status = SessionStatus.Running,
            TargetSeconds = req.TargetSeconds,
            StartedAt = now
        };
        _db.StudySessions.Add(session);
        await _db.SaveChangesAsync();
        return Ok(ToDto(session, now));
    }

    [HttpPost("pause")]
    public async Task<ActionResult<SessionResponse>> Pause()
    {
        var s = await GetActive();
        if (s is null || s.Status != SessionStatus.Running)
            return BadRequest(new { message = "Aucune séance en cours à mettre en pause." });

        var now = DateTime.UtcNow;
        s.Status = SessionStatus.Paused;
        s.PausedAt = now;
        await _db.SaveChangesAsync();
        return Ok(ToDto(s, now));
    }

    [HttpPost("resume")]
    public async Task<ActionResult<SessionResponse>> Resume()
    {
        var s = await GetActive();
        if (s is null || s.Status != SessionStatus.Paused)
            return BadRequest(new { message = "Aucune séance en pause à reprendre." });

        var now = DateTime.UtcNow;
        s.PausedSeconds += (int)(now - s.PausedAt!.Value).TotalSeconds;
        s.PausedAt = null;
        s.Status = SessionStatus.Running;
        await _db.SaveChangesAsync();
        return Ok(ToDto(s, now));
    }

    [HttpPost("stop")]
    public async Task<ActionResult<SessionResponse>> Stop()
    {
        var s = await GetActive();
        if (s is null)
            return BadRequest(new { message = "Aucune séance active." });

        var now = DateTime.UtcNow;
        if (s.Status == SessionStatus.Paused)
        {
            s.PausedSeconds += (int)(now - s.PausedAt!.Value).TotalSeconds;
            s.PausedAt = null;
        }

        s.EndedAt = now;
        s.Status = SessionStatus.Completed;
        var duration = Elapsed(s, now);

        // RG01 / RG03 : validation et plafond de durée
        s.DurationSeconds = Math.Min(duration, MaxSessionSeconds);
        s.IsValid = s.DurationSeconds >= MinValidSeconds;

        await _db.SaveChangesAsync();
        return Ok(ToDto(s, now));
    }

    // Séance en cours (pour récupérer après fermeture/redémarrage de l'app)
    [HttpGet("current")]
    public async Task<ActionResult<SessionResponse>> Current()
    {
        var s = await GetActive();
        if (s is null) return NoContent();
        return Ok(ToDto(s, DateTime.UtcNow));
    }

    [HttpGet("history")]
    public async Task<ActionResult<List<SessionResponse>>> History([FromQuery] int page = 1)
    {
        var now = DateTime.UtcNow;
        var list = await _db.StudySessions
            .AsNoTracking()
            .Include(s => s.Subject)
            .Where(s => s.UserId == UserId && s.Status == SessionStatus.Completed)
            .OrderByDescending(s => s.StartedAt)
            .Skip((Math.Max(page, 1) - 1) * 20)
            .Take(20)
            .ToListAsync();

        return Ok(list.Select(s => ToDto(s, now)).ToList());
    }
}