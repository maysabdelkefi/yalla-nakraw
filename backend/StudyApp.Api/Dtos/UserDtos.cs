using System.ComponentModel.DataAnnotations;

namespace StudyApp.Api.Dtos;

public class UpdateProfileRequest
{
    [Required] public string FirstName { get; set; } = "";
    [Required] public string LastName { get; set; } = "";
    [Required, MinLength(3)] public string Username { get; set; } = "";
    public string? Country { get; set; }
    public string? TimeZone { get; set; }
}