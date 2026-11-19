using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/users")]
[Authorize]
public class UsersController : ControllerBase
{
    private readonly AppDbContext _db;
    public UsersController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub")!);

    private static object ToDto(Models.User u) => new
    {
        u.Id, u.FirstName, u.LastName, u.Username,
        u.Email, u.Country, u.PhotoUrl, u.TimeZone, u.CreatedAt
    };

    [HttpGet("profile")]
    public async Task<IActionResult> GetProfile()
    {
        var u = await _db.Users.AsNoTracking().FirstOrDefaultAsync(x => x.Id == UserId);
        if (u is null) return NotFound();
        return Ok(ToDto(u));
    }

    [HttpPut("profile")]
    public async Task<IActionResult> UpdateProfile(UpdateProfileRequest req)
    {
        var u = await _db.Users.FirstOrDefaultAsync(x => x.Id == UserId);
        if (u is null) return NotFound();

        var username = req.Username.Trim();
        if (await _db.Users.AnyAsync(x => x.Username == username && x.Id != u.Id))
            return Conflict(new { message = "Pseudonyme déjà utilisé." });

        u.FirstName = req.FirstName.Trim();
        u.LastName = req.LastName.Trim();
        u.Username = username;
        u.Country = req.Country;
        if (!string.IsNullOrWhiteSpace(req.TimeZone)) u.TimeZone = req.TimeZone;

        await _db.SaveChangesAsync();
        return Ok(ToDto(u));
    }

    // Suppression du compte et de toutes ses données (cahier des charges, module 1)
    [HttpDelete("profile")]
    public async Task<IActionResult> DeleteAccount()
    {
        var u = await _db.Users.FirstOrDefaultAsync(x => x.Id == UserId);
        if (u is null) return NotFound();
        _db.Users.Remove(u);
        await _db.SaveChangesAsync();
        return NoContent();
    }
}