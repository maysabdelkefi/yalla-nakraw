using System.ComponentModel.DataAnnotations;

namespace StudyApp.Api.Dtos;

public class CreateSubjectRequest
{
    [Required, MaxLength(50)] public string Name { get; set; } = "";
    [MaxLength(9)] public string Color { get; set; } = "#4F46E5";
}