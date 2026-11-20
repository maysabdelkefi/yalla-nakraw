using System.ComponentModel.DataAnnotations;

namespace StudyApp.Api.Dtos;

public class CreateRoomDto
{
    [Required, MinLength(3), MaxLength(50)]
    public string Name { get; set; } = string.Empty;
    public int? SubjectId { get; set; }
    public int MaxMembers { get; set; } = 10;
    public bool IsPrivate { get; set; } = false;
}

public class JoinRoomDto
{
    [Required]
    public string Code { get; set; } = string.Empty;
}