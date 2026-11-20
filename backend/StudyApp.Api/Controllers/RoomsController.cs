using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/rooms")]
[Authorize]
public class RoomsController : ControllerBase
{
    private readonly AppDbContext _db;
    public RoomsController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier) 
                                   ?? User.FindFirstValue("sub") ?? "0");

    // Liste des salles publiques actives
    [HttpGet]
    public async Task<IActionResult> List()
    {
        var rooms = await _db.StudyRooms.AsNoTracking()
            .Include(r => r.Subject)
            .Include(r => r.CreatedBy)
            .Include(r => r.Participants)
            .Where(r => r.IsActive && !r.IsPrivate)
            .OrderByDescending(r => r.CreatedAt)
            .Select(r => new {
                id = r.Id,
                name = r.Name,
                code = r.Code,
                creator = r.CreatedBy!.Username,
                subjectName = r.Subject != null ? r.Subject.Name : null,
                subjectColor = r.Subject != null ? r.Subject.Color : null,
                currentMembers = r.Participants.Count,
                maxMembers = r.MaxMembers,
                isPrivate = r.IsPrivate
            })
            .ToListAsync();

        return Ok(rooms);
    }

    // Créer une nouvelle salle
    [HttpPost]
    public async Task<IActionResult> Create(CreateRoomDto dto)
    {
        // Générer un code unique aléatoire de 6 lettres/chiffres
        string code;
        do {
            code = Guid.NewGuid().ToString("N")[..6].ToUpper();
        } while (await _db.StudyRooms.AnyAsync(r => r.Code == code));

        var room = new StudyRoom
        {
            Name = dto.Name.Trim(),
            Code = code,
            CreatedById = UserId,
            SubjectId = dto.SubjectId,
            MaxMembers = dto.MaxMembers > 0 ? dto.MaxMembers : 10,
            IsPrivate = dto.IsPrivate,
            IsActive = true
        };

        _db.StudyRooms.Add(room);
        await _db.SaveChangesAsync();

        // Le créateur rejoint directement
        _db.RoomParticipants.Add(new RoomParticipant { RoomId = room.Id, UserId = UserId });
        await _db.SaveChangesAsync();

        return Ok(new { id = room.Id, code = room.Code, name = room.Name });
    }

    // Rejoindre par code
    [HttpPost("join-by-code")]
    public async Task<IActionResult> JoinByCode(JoinRoomDto dto)
    {
        var code = dto.Code.Trim().ToUpper();
        var room = await _db.StudyRooms.Include(r => r.Participants)
            .FirstOrDefaultAsync(r => r.Code == code && r.IsActive);

        if (room == null) return NotFound(new { message = "Salle introuvable ou fermée." });

        if (room.Participants.Count >= room.MaxMembers && !room.Participants.Any(p => p.UserId == UserId))
            return BadRequest(new { message = "La salle est pleine." });

        if (!room.Participants.Any(p => p.UserId == UserId))
        {
            _db.RoomParticipants.Add(new RoomParticipant { RoomId = room.Id, UserId = UserId });
            await _db.SaveChangesAsync();
        }

        return Ok(new { id = room.Id, name = room.Name, code = room.Code });
    }

    // Détails de la salle + participants
    [HttpGet("{id:int}")]
    public async Task<IActionResult> Get(int id)
    {
        var room = await _db.StudyRooms.AsNoTracking()
            .Include(r => r.Subject)
            .Include(r => r.Participants).ThenInclude(p => p.User)
            .FirstOrDefaultAsync(r => r.Id == id && r.IsActive);

        if (room == null) return NotFound();

        return Ok(new {
            id = room.Id,
            name = room.Name,
            code = room.Code,
            subjectName = room.Subject?.Name,
            participants = room.Participants.Select(p => new {
                userId = p.UserId,
                username = p.User!.Username,
                firstName = p.User.FirstName
            })
        });
    }

    // Récupérer les messages précédents
    [HttpGet("{id:int}/messages")]
    public async Task<IActionResult> Messages(int id)
    {
        var msgs = await _db.RoomMessages.AsNoTracking()
            .Include(m => m.User)
            .Where(m => m.RoomId == id)
            .OrderBy(m => m.SentAt)
            .Take(50)
            .Select(m => new {
                id = m.Id,
                roomId = m.RoomId,
                userId = m.UserId,
                username = m.User!.Username,
                content = m.Content,
                sentAt = m.SentAt
            })
            .ToListAsync();

        return Ok(msgs);
    }

    // Quitter la salle
    [HttpPost("{id:int}/leave")]
    public async Task<IActionResult> Leave(int id)
    {
        var part = await _db.RoomParticipants.FirstOrDefaultAsync(p => p.RoomId == id && p.UserId == UserId);
        if (part != null)
        {
            _db.RoomParticipants.Remove(part);
            await _db.SaveChangesAsync();
        }
        return Ok();
    }
}