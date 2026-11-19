using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/challenges")]
[Authorize]
public class ChallengesController : ControllerBase
{
    private const string CodeChars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

    private readonly AppDbContext _db;
    public ChallengesController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub")!);

    private static object ToDto(Challenge c, int participants, int mySeconds) => new
    {
        id = c.Id,
        name = c.Name,
        type = (int)c.Type,
        targetSeconds = c.TargetSeconds,
        startDate = c.StartDate,
        endDate = c.EndDate,
        code = c.Code,
        participants,
        mySeconds,
        ended = DateTime.UtcNow > c.EndDate
    };

    private async Task<string> NewCode()
    {
        while (true)
        {
            var code = new string(Enumerable.Range(0, 6)
                .Select(_ => CodeChars[Random.Shared.Next(CodeChars.Length)])
                .ToArray());
            if (!await _db.Challenges.AnyAsync(c => c.Code == code)) return code;
        }
    }

    // RG04 : séances terminées, valides, démarrées pendant la période du challenge
    private Task<int> MySeconds(Challenge c) =>
        _db.StudySessions
            .AsNoTracking()
            .Where(s => s.UserId == UserId
                        && s.Status == SessionStatus.Completed
                        && s.IsValid
                        && s.StartedAt >= c.StartDate
                        && s.StartedAt <= c.EndDate)
            .SumAsync(s => s.DurationSeconds);

    [HttpPost]
    public async Task<IActionResult> Create(CreateChallengeRequest req)
    {
        if ((int)req.Type > 1)
            return BadRequest(new { message = "Ce type de challenge arrive bientôt." });
        if (req.Type == ChallengeType.TimeGoal && req.TargetSeconds is null)
            return BadRequest(new { message = "Un Time Goal demande un objectif de temps." });

        var now = DateTime.UtcNow;
        var c = new Challenge
        {
            CreatorId = UserId,
            Name = req.Name.Trim(),
            Type = req.Type,
            TargetSeconds = req.Type == ChallengeType.TimeGoal ? req.TargetSeconds : null,
            StartDate = now,
            EndDate = now.AddDays(req.DurationDays),
            Code = await NewCode(),
            CreatedAt = now
        };
        c.Participants.Add(new ChallengeParticipant { UserId = UserId, JoinedAt = now });

        _db.Challenges.Add(c);
        await _db.SaveChangesAsync();
        return Ok(ToDto(c, 1, 0));
    }

    // Mes challenges (ceux auxquels je participe)
    [HttpGet]
    public async Task<IActionResult> List()
    {
        var list = await _db.Challenges
            .AsNoTracking()
            .Include(c => c.Participants)
            .Where(c => c.Participants.Any(p => p.UserId == UserId))
            .OrderByDescending(c => c.EndDate)
            .ToListAsync();

        var result = new List<object>();
        foreach (var c in list)
            result.Add(ToDto(c, c.Participants.Count, await MySeconds(c)));
        return Ok(result);
    }

    private async Task<IActionResult> JoinInternal(Challenge? c)
    {
        if (c is null)
            return NotFound(new { message = "Challenge introuvable." });
        if (DateTime.UtcNow > c.EndDate)
            return BadRequest(new { message = "Ce challenge est terminé." });
        if (await _db.ChallengeParticipants.AnyAsync(p => p.ChallengeId == c.Id && p.UserId == UserId))
            return Conflict(new { message = "Tu participes déjà à ce challenge." });

        _db.ChallengeParticipants.Add(new ChallengeParticipant
        {
            ChallengeId = c.Id,
            UserId = UserId,
            JoinedAt = DateTime.UtcNow
        });
        await _db.SaveChangesAsync();
        return Ok(new { id = c.Id, name = c.Name });
    }

    [HttpPost("{id:int}/join")]
    public async Task<IActionResult> Join(int id) =>
        await JoinInternal(await _db.Challenges.FirstOrDefaultAsync(x => x.Id == id));

    [HttpPost("join")]
    public async Task<IActionResult> JoinByCode(JoinByCodeRequest req)
    {
        var code = req.Code.Trim().ToUpperInvariant();
        return await JoinInternal(await _db.Challenges.FirstOrDefaultAsync(x => x.Code == code));
    }

    [HttpGet("{id:int}/ranking")]
    public async Task<IActionResult> Ranking(int id)
    {
        var c = await _db.Challenges.AsNoTracking().FirstOrDefaultAsync(x => x.Id == id);
        if (c is null) return NotFound();

        var members = await _db.ChallengeParticipants
            .AsNoTracking()
            .Where(p => p.ChallengeId == id)
            .Select(p => new { p.UserId, Username = p.User!.Username })
            .ToListAsync();

        if (!members.Any(m => m.UserId == UserId)) return Forbid();

        var ids = members.Select(m => m.UserId).ToList();
        var sums = await _db.StudySessions
            .AsNoTracking()
            .Where(s => ids.Contains(s.UserId)
                        && s.Status == SessionStatus.Completed
                        && s.IsValid
                        && s.StartedAt >= c.StartDate
                        && s.StartedAt <= c.EndDate)
            .GroupBy(s => s.UserId)
            .Select(g => new { UserId = g.Key, Seconds = g.Sum(x => x.DurationSeconds) })
            .ToListAsync();
        var byUser = sums.ToDictionary(x => x.UserId, x => x.Seconds);

        var ranking = members
            .Select(m => new { m.UserId, m.Username, Seconds = byUser.GetValueOrDefault(m.UserId) })
            .OrderByDescending(x => x.Seconds)
            .ThenBy(x => x.Username)
            .Select((x, i) => new
            {
                rank = i + 1,
                userId = x.UserId,
                username = x.Username,
                seconds = x.Seconds,
                completed = c.TargetSeconds != null && x.Seconds >= c.TargetSeconds,
                isMe = x.UserId == UserId
            })
            .ToList();

        return Ok(new
        {
            challenge = ToDto(c, members.Count, byUser.GetValueOrDefault(UserId)),
            ranking
        });
    }
}