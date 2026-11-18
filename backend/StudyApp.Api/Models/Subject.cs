namespace StudyApp.Api.Models;

public class Subject
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public string Name { get; set; } = "";
    public string Color { get; set; } = "#4F46E5";

    public User? User { get; set; }
}