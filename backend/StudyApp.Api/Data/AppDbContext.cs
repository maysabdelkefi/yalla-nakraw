using Microsoft.EntityFrameworkCore;
using StudyApp.Api.Models;

namespace StudyApp.Api.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }

    public DbSet<User> Users => Set<User>();
    public DbSet<Subject> Subjects => Set<Subject>();
    public DbSet<StudySession> StudySessions => Set<StudySession>();
    public DbSet<Challenge> Challenges => Set<Challenge>();
    public DbSet<ChallengeParticipant> ChallengeParticipants => Set<ChallengeParticipant>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.Entity<User>().HasIndex(u => u.Email).IsUnique();
        b.Entity<User>().HasIndex(u => u.Username).IsUnique();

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
    }
}