internal static class WindowsTools
{
    internal static string FindExecutable(string fileName)
    {
        foreach (string directory in GetSearchDirectories())
        {
            if (!Path.IsPathFullyQualified(directory))
                continue;

            string candidate = Path.Combine(directory, fileName);
            if (!File.Exists(candidate))
                continue;

            try
            {
                string executable = Path.GetFullPath(candidate);
                FileSystemInfo? target = File.ResolveLinkTarget(executable, returnFinalTarget: true);
                if (target == null)
                    return executable;

                if (File.Exists(target.FullName))
                {
                    return target.Name.Equals(fileName, StringComparison.OrdinalIgnoreCase)
                        ? target.FullName
                        : executable;
                }
            }
            catch (Exception error) when (error is IOException or UnauthorizedAccessException)
            {
                continue;
            }
        }

        throw new FileNotFoundException($"Windows 실행 파일을 찾을 수 없습니다: {fileName}", fileName);
    }

    internal static string GetFfmpegDirectory()
    {
        return Path.GetDirectoryName(FindExecutable("ffmpeg.exe"))!;
    }

    internal static string GetProcessPath(params string[] toolDirectories)
    {
        return string.Join(
            Path.PathSeparator,
            toolDirectories
                .Append(Environment.GetEnvironmentVariable("PATH"))
                .Where(path => !string.IsNullOrEmpty(path))
        );
    }

    private static IEnumerable<string> GetSearchDirectories()
    {
        string baseDirectory = AppContext.BaseDirectory;
        yield return Path.Combine(baseDirectory, "tools");
        yield return Path.Combine(baseDirectory, "..", "tools");
        yield return baseDirectory;

        foreach (var scope in new[]
        {
            EnvironmentVariableTarget.Process,
            EnvironmentVariableTarget.User,
            EnvironmentVariableTarget.Machine
        })
        {
            string? path = Environment.GetEnvironmentVariable("PATH", scope);
            if (string.IsNullOrEmpty(path))
                continue;

            string expandedPath = Environment.ExpandEnvironmentVariables(path);
            foreach (string entry in expandedPath.Split(
                Path.PathSeparator,
                StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
            {
                yield return entry.Trim('"');
            }
        }

        yield return Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Microsoft", "WinGet", "Links"
        );

        string programFiles = Environment.GetEnvironmentVariable("ProgramW6432")
            ?? Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
        yield return Path.Combine(programFiles, "WinGet", "Links");
        yield return Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86),
            "WinGet", "Links"
        );
    }
}
