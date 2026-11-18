namespace StudyApp.Api.Dtos;

public class DailyStat
{
    public string Date { get; set; } = "";
    public int Seconds { get; set; }
}

public class DashboardResponse
{
    public int TodaySeconds { get; set; }
    public int WeekSeconds { get; set; }
    public int MonthSeconds { get; set; }
    public int TotalSeconds { get; set; }
    public int SessionCount { get; set; }
    public int AverageSessionSeconds { get; set; }
    public int CurrentStreak { get; set; }
    public List<DailyStat> Last7Days { get; set; } = new();
}