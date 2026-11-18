using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Data;
using StudyApp.Api.Dtos;
using StudyApp.Api.Models;

namespace StudyApp.Api.Controllers;

[ApiController]
[Route("api/statistics")]
[Authorize]
public class StatisticsController : ControllerBase
{
    private const int StreakMinSeconds = 600; // RG05 : seuil minimum par jour (10 min)

    private readonly AppDbContext _db;
    public StatisticsController(AppDbContext db) => _db = db;

    private int UserId => int.Parse(User.FindFirstValue("sub")!);

    [HttpGet("dashboard")]
    public async Task<ActionResult<DashboardResponse>> Dashboard()
    {
        var user = await _db.Users.AsNoTracking().FirstAsync(u => u.Id == UserId);

        // Fuseau horaire de l'utilisateur (RG05)
        TimeZoneInfo tz;
        try { tz = TimeZoneInfo.FindSystemTimeZoneById(user.TimeZone); }
        catch { tz = TimeZoneInfo.Utc; }

        var sessions = await _db.StudySessions
            .AsNoTracking()
            .Where(s => s.UserId == UserId
                        && s.Status == SessionStatus.Completed
                        && s.IsValid)
            .Select(s => new { s.StartedAt, s.DurationSeconds })
            .ToListAsync();

        // Regrouper par jour local
        var byDay = sessions
            .GroupBy(s => DateOnly.FromDateTime(
                TimeZoneInfo.ConvertTimeFromUtc(
                    DateTime.SpecifyKind(s.StartedAt, DateTimeKind.Utc), tz)))
            .ToDictionary(g => g.Key, g => g.Sum(x => x.DurationSeconds));

        var today = DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, tz));

        // Début de semaine (lundi)
        var diff = ((int)today.DayOfWeek + 6) % 7;
        var weekStart = today.AddDays(-diff);
        var monthStart = new DateOnly(today.Year, today.Month, 1);

        int SumFrom(DateOnly from) => byDay.Where(kv => kv.Key >= from).Sum(kv => kv.Value);

        // Série de jours consécutifs
        var streak = 0;
        var day = today;
        // si aujourd'hui n'atteint pas encore le seuil, on compte à partir d'hier
        if (!byDay.TryGetValue(day, out var t) || t < StreakMinSeconds)
            day = day.AddDays(-1);
        while (byDay.TryGetValue(day, out var secs) && secs >= StreakMinSeconds)
        {
            streak++;
            day = day.AddDays(-1);
        }

        var last7 = Enumerable.Range(0, 7)
            .Select(i => today.AddDays(-6 + i))
            .Select(d => new DailyStat
            {
                Date = d.ToString("yyyy-MM-dd"),
                Seconds = byDay.TryGetValue(d, out var v) ? v : 0
            })
            .ToList();

        var total = sessions.Sum(s => s.DurationSeconds);

        return Ok(new DashboardResponse
        {
            TodaySeconds = byDay.TryGetValue(today, out var td) ? td : 0,
            WeekSeconds = SumFrom(weekStart),
            MonthSeconds = SumFrom(monthStart),
            TotalSeconds = total,
            SessionCount = sessions.Count,
            AverageSessionSeconds = sessions.Count == 0 ? 0 : total / sessions.Count,
            CurrentStreak = streak,
            Last7Days = last7
        });
    }
}