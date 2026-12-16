# Base dotnet image
FROM mcr.microsoft.com/dotnet/aspnet:11.0.1 AS base
WORKDIR /app
EXPOSE 80
EXPOSE 443

# Add curl to template.
# CDP PLATFORM HEALTHCHECK REQUIREMENT
# Remove Pebble (unused service manager in the Ubuntu base image) whose embedded
# Go stdlib is flagged as vulnerable. Not managed by dpkg, so apt can't patch it.
RUN apt update && \
    apt upgrade -y && \
    apt install curl -y && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/* && \
    rm -f /usr/bin/pebble && \
    rm -rf /var/lib/pebble

# Build stage image
FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build
WORKDIR /src

COPY . .
WORKDIR "/src"

RUN --mount=type=secret,id=nuget_pat \
    DEFRA_NUGET_PAT="$(cat /run/secrets/nuget_pat)" dotnet restore

# unit test and code coverage
RUN dotnet test --project tests/TradeTracesNTStub.Test/TradeTracesNTStub.Test.csproj --filter-not-trait Category=IntegrationTests --no-restore

FROM build AS publish
RUN dotnet publish src/Api.TradeTracesNTStub -c Release -o /app/publish /p:UseAppHost=false --no-restore


ENV ASPNETCORE_FORWARDEDHEADERS_ENABLED=true

# Final production image
FROM base AS final
WORKDIR /app
COPY --from=publish /app/publish .
EXPOSE 8085
USER app
ENTRYPOINT ["dotnet", "Api.TradeTracesNTStub.dll"]
