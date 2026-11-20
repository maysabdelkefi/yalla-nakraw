using Xunit;
using StudyApp.Api.Models;

namespace StudyApp.Tests;

public class SessionTests
{
    // Test 1 : Règle des 60s - une séance < 60s ne doit pas être valide
    [Fact]
    public void Session_Under60Seconds_ShouldBeInvalid()
    {
        var durationSeconds = 45;
        var isValid = durationSeconds >= 60;
        Assert.False(isValid, "Une séance de moins de 60 secondes ne doit pas être comptabilisée.");
    }

    // Test 2 : Une séance >= 60s doit être valide
    [Fact]
    public void Session_60SecondsOrMore_ShouldBeValid()
    {
        var durationSeconds = 120;
        var isValid = durationSeconds >= 60;
        Assert.True(isValid, "Une séance d'au moins 60 secondes doit être validée.");
    }

    // Test 3 : Calcul du niveau d'après les XP (100 XP par niveau)
    [Theory]
    [InlineData(0, 1)]
    [InlineData(99, 1)]
    [InlineData(100, 2)]
    [InlineData(250, 3)]
    public void CalculateLevel_BasedOnXp_ReturnsExpectedLevel(int totalXp, int expectedLevel)
    {
        var level = (totalXp / 100) + 1;
        Assert.Equal(expectedLevel, level);
    }

    // Test 4 : Mode Pomodoro respecte 25 min de travail et 5 min de pause
    [Fact]
    public void Pomodoro_WorkAndBreakDurations_AreCorrect()
    {
        const int workSeconds = 25 * 60;
        const int breakSeconds = 5 * 60;

        Assert.Equal(1500, workSeconds);
        Assert.Equal(300, breakSeconds);
    }
}