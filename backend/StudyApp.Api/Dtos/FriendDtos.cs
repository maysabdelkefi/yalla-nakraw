using System.ComponentModel.DataAnnotations;

namespace StudyApp.Api.Dtos;

public class InviteRequest
{
    [Required] public string Username { get; set; } = "";
}