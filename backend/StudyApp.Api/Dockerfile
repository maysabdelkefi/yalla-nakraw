# Étape 1 : Compilation (Build)
FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src

# Copier les fichiers projets et restaurer les dépendances
COPY ["backend/StudyApp.Api/StudyApp.Api.csproj", "backend/StudyApp.Api/"]
RUN dotnet restore "backend/StudyApp.Api/StudyApp.Api.csproj"

# Copier tout le reste et compiler en Release
COPY . .
WORKDIR "/src/backend/StudyApp.Api"
RUN dotnet publish "StudyApp.Api.csproj" -c Release -o /app/publish /p:UseAppHost=false

# Étape 2 : Image finale légère d'exécution (Runtime)
FROM mcr.microsoft.com/dotnet/aspnet:8.0 AS final
WORKDIR /app
COPY --from=build /app/publish .

# Exposer le port de l'API
EXPOSE 5147
ENV ASPNETCORE_URLS=http://+:5147

ENTRYPOINT ["dotnet", "StudyApp.Api.dll"]