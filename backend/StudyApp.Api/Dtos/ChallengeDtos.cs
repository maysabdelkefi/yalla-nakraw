using System.ComponentModel.DataAnnotations;
using StudyApp.Api.Models;

namespace StudyApp.Api.Dtos;

public class CreateChallengeRequest
{
    [Required, MaxLength(60)] public string Name { get; set; } = "";
    public ChallengeType Type { get; set; }
    [Range(60, 3600000)] public int? TargetSeconds { get; set; }
    [Range(1, 90)] public int DurationDays { get; set; } = 7;
}

public class JoinByCodeRequest
{
    [Required] public string Code { get; set; } = "";
}