# syntax=docker/dockerfile:1

FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build
WORKDIR /src

COPY src/Blogifier/Blogifier.csproj src/Blogifier/
COPY src/Blogifier.Admin/Blogifier.Admin.csproj src/Blogifier.Admin/
COPY src/Blogifier.Core/Blogifier.Core.csproj src/Blogifier.Core/
COPY src/Blogifier.Shared/Blogifier.Shared.csproj src/Blogifier.Shared/

RUN dotnet restore src/Blogifier/Blogifier.csproj

COPY . .
RUN dotnet publish src/Blogifier/Blogifier.csproj \
    --configuration Release \
    --output /app/publish \
    --no-restore \
    /p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:11.0 AS final
WORKDIR /app

ENV ASPNETCORE_HTTP_PORTS=8080 \
    Blogifier__DbProvider=SQLite \
    Blogifier__ConnString="Data Source=/app/data/Blog.db"

COPY --from=build /app/publish .
COPY --from=build /src/src/Blogifier/App_Data/Blog.db /app/seed/Blog.db
COPY --from=build /app/publish/wwwroot/data /app/seed/media

# Store the SQLite database and uploaded media in /app/data, outside the image.
# The repository copy (src/Blogifier/App_Data/Blog.db) is only a seed: it is copied
# to /app/data on first start and never overwrites an existing database there.
# Files and folders from src/Blogifier/wwwroot/data are seeded into /app/data/media
# on start without overwriting existing media.
# wwwroot/data is linked to /app/data/media so uploads are served from the same persistent volume
# without exposing the database file itself.
RUN mkdir -p /app/data/media /app/Logs \
    && rm -rf /app/wwwroot/data \
    && ln -s /app/data/media /app/wwwroot/data

EXPOSE 8080
VOLUME ["/app/data"]

ENTRYPOINT ["/bin/sh", "-c", "mkdir -p /app/data/media && if [ ! -f /app/data/Blog.db ]; then cp /app/seed/Blog.db /app/data/Blog.db; fi && cp -rn /app/seed/media/. /app/data/media/ >/dev/null 2>&1; exec dotnet Blogifier.dll"]
