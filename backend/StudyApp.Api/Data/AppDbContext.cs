using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Models;

namespace StudyApp.Api.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }
    public DbSet<PlannedSession> PlannedSessions => Set<PlannedSession>();
    public DbSet<User> Users => Set<User>();
    public DbSet<Subject> Subjects => Set<Subject>();
    public DbSet<StudySession> StudySessions => Set<StudySession>();
    public DbSet<Challenge> Challenges => Set<Challenge>();
    public DbSet<ChallengeParticipant> ChallengeParticipants => Set<ChallengeParticipant>();
    public DbSet<Achievement> Achievements => Set<Achievement>();
    public DbSet<UserAchievement> UserAchievements => Set<UserAchievement>();
    public DbSet<Friendship> Friendships => Set<Friendship>();
    public DbSet<SessionReaction> SessionReactions => Set<SessionReaction>();
    public DbSet<StudyRoom> StudyRooms => Set<StudyRoom>();
    public DbSet<RoomParticipant> RoomParticipants => Set<RoomParticipant>();
    public DbSet<RoomMessage> RoomMessages => Set<RoomMessage>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<PlannedSession>().HasOne(p => p.User).WithMany().HasForeignKey(p => p.UserId);
        b.Entity<PlannedSession>().HasOne(p => p.Subject).WithMany().HasForeignKey(p => p.SubjectId).OnDelete(DeleteBehavior.SetNull);

        b.Entity<User>().HasIndex(u => u.Email).IsUnique();
        b.Entity<User>().HasIndex(u => u.Username).IsUnique();
        b.Entity<StudyRoom>().HasIndex(r => r.Code).IsUnique();
        b.Entity<RoomParticipant>().HasIndex(p => new { p.RoomId, p.UserId }).IsUnique();
        b.Entity<StudySession>()
            .HasIndex(s => new { s.UserId, s.StartedAt });

        b.Entity<StudySession>()
            .HasOne(s => s.Subject)
            .WithMany()
            .HasForeignKey(s => s.SubjectId)
            .OnDelete(DeleteBehavior.SetNull);

        b.Entity<Challenge>().HasIndex(c => c.Code).IsUnique();
        b.Entity<Challenge>()
            .HasOne(c => c.Creator)
            .WithMany()
            .HasForeignKey(c => c.CreatorId);

        b.Entity<ChallengeParticipant>()
            .HasIndex(p => new { p.ChallengeId, p.UserId })
            .IsUnique();
        b.Entity<ChallengeParticipant>()
            .HasOne(p => p.User)
            .WithMany()
            .HasForeignKey(p => p.UserId);

        b.Entity<Achievement>().HasIndex(a => a.Code).IsUnique();
        b.Entity<UserAchievement>()
            .HasIndex(u => new { u.UserId, u.AchievementId })
            .IsUnique();
        b.Entity<UserAchievement>()
            .HasOne(u => u.User).WithMany().HasForeignKey(u => u.UserId);
        b.Entity<UserAchievement>()
            .HasOne(u => u.Achievement).WithMany().HasForeignKey(u => u.AchievementId);

        b.Entity<Friendship>().HasIndex(f => new { f.RequesterId, f.AddresseeId }).IsUnique();
        b.Entity<Friendship>().HasOne(f => f.Requester).WithMany().HasForeignKey(f => f.RequesterId);
        b.Entity<Friendship>().HasOne(f => f.Addressee).WithMany().HasForeignKey(f => f.AddresseeId);

        b.Entity<SessionReaction>().HasIndex(r => new { r.SessionId, r.UserId }).IsUnique();
        b.Entity<SessionReaction>().HasOne<StudySession>().WithMany().HasForeignKey(r => r.SessionId);
        b.Entity<SessionReaction>().HasOne<User>().WithMany().HasForeignKey(r => r.UserId);

        // Badges du cahier des charges (modifiables ensuite directement en base)
        b.Entity<Achievement>().HasData(
            new Achievement { Id = 1, Code = "first_step", Name = "First Step",
                Description = "Terminer ta première séance", Icon = "🌱",
                Metric = AchievementMetric.SessionCount, Threshold = 1, XpReward = 20 },
            new Achievement { Id = 2, Code = "focus_master", Name = "Focus Master",
                Description = "Étudier 10 heures au total", Icon = "🎯",
                Metric = AchievementMetric.TotalSeconds, Threshold = 36000, XpReward = 100 },
            new Achievement { Id = 3, Code = "night_owl", Name = "Night Owl",
                Description = "5 séances nocturnes (22h à 5h)", Icon = "🦉",
                Metric = AchievementMetric.NightSessions, Threshold = 5, XpReward = 50 },
            new Achievement { Id = 4, Code = "consistency", Name = "Consistency",
                Description = "7 jours consécutifs d'étude", Icon = "🔥",
                Metric = AchievementMetric.BestStreakDays, Threshold = 7, XpReward = 100 },
            new Achievement { Id = 5, Code = "study_champion", Name = "Study Champion",
                Description = "Étudier 100 heures au total", Icon = "🏆",
                Metric = AchievementMetric.TotalSeconds, Threshold = 360000, XpReward = 500 }
        );
    }
}