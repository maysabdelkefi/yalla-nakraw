using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/planner")]
[Authorize]
public class PlannerController : ControllerBase
{
    private readonly AppDbContext _db;
    public PlannerController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub") 
                                   ?? User.FindFirstValue(ClaimTypes.NameIdentifier)!);

    // Liste des séances planifiées
    [HttpGet]
    public async Task<IActionResult> List()
    {
        var list = await _db.PlannedSessions.AsNoTracking()
            .Include(p => p.Subject)
            .Where(p => p.UserId == UserId)
            .OrderBy(p => p.ScheduledFor)
            .Select(p => new {
                id = p.Id,
                title = p.Title,
                subjectId = p.SubjectId,
                subjectName = p.Subject != null ? p.Subject.Name : null,
                subjectColor = p.Subject != null ? p.Subject.Color : null,
                scheduledFor = p.ScheduledFor,
                targetMinutes = p.TargetMinutes,
                status = (int)p.Status
            })
            .ToListAsync();

        return Ok(list);
    }

    // Planifier une séance
    [HttpPost]
    public async Task<IActionResult> Create(CreatePlannedSessionDto dto)
    {
        var planned = new PlannedSession
        {
            UserId = UserId,
            Title = dto.Title.Trim(),
            SubjectId = dto.SubjectId,
            ScheduledFor = dto.ScheduledFor.ToUniversalTime(),
            TargetMinutes = dto.TargetMinutes,
            Status = PlannedStatus.Pending
        };

        _db.PlannedSessions.Add(planned);
        await _db.SaveChangesAsync();

        return Ok(planned);
    }

    // Marquer comme terminée ou annuler
    [HttpPost("{id:int}/status")]
    public async Task<IActionResult> UpdateStatus(int id, [FromQuery] int status)
    {
        var p = await _db.PlannedSessions.FirstOrDefaultAsync(x => x.Id == id && x.UserId == UserId);
        if (p == null) return NotFound();

        p.Status = (PlannedStatus)status;
        await _db.SaveChangesAsync();
        return Ok();
    }

    // Supprimer une séance planifiée
    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id)
    {
        var p = await _db.PlannedSessions.FirstOrDefaultAsync(x => x.Id == id && x.UserId == UserId);
        if (p == null) return NotFound();

        _db.PlannedSessions.Remove(p);
        await _db.SaveChangesAsync();
        return NoContent();
    }
}