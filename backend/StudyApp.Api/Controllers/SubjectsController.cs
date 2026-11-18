using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/subjects")]
[Authorize]
public class SubjectsController : ControllerBase
{
    private readonly AppDbContext _db;
    public SubjectsController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub")!);

    [HttpGet]
    public async Task<IActionResult> List()
    {
        var list = await _db.Subjects
            .AsNoTracking()
            .Where(s => s.UserId == UserId)
            .OrderBy(s => s.Name)
            .Select(s => new { s.Id, s.Name, s.Color })
            .ToListAsync();
        return Ok(list);
    }

    [HttpPost]
    public async Task<IActionResult> Create(CreateSubjectRequest req)
    {
        var name = req.Name.Trim();
        if (await _db.Subjects.AnyAsync(s => s.UserId == UserId && s.Name == name))
            return Conflict(new { message = "Cette matière existe déjà." });

        var subject = new Subject { UserId = UserId, Name = name, Color = req.Color };
        _db.Subjects.Add(subject);
        await _db.SaveChangesAsync();
        return Ok(new { subject.Id, subject.Name, subject.Color });
    }

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id)
    {
        var s = await _db.Subjects.FirstOrDefaultAsync(x => x.Id == id && x.UserId == UserId);
        if (s is null) return NotFound();
        _db.Subjects.Remove(s);
        await _db.SaveChangesAsync();
        return NoContent();
    }
}