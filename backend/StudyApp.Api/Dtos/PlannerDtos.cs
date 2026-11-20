using System.ComponentModel.DataAnnotations;

namespace StudyApp.Api.Dtos;

public class CreatePlannedSessionDto
{
    [Required]
    public string Title { get; set; } = string.Empty;
    public int? SubjectId { get; set; }
    [Required]
    public DateTime ScheduledFor { get; set; }
    [Range(5, 360)]
    public int TargetMinutes { get; set; } = 30;
}