function SiStER_ExportCodebase(outputFile, rootDir)
% SiStER_ExportCodebase Bundles core MATLAB scripts (.m), .gitignore, and README
% into a single plain-text file (default: 'sister_codebase.txt').
%
% Usage:
%   SiStER_ExportCodebase()
%   SiStER_ExportCodebase('sister_codebase.txt')
%   SiStER_ExportCodebase('sister_codebase.txt', pwd)

if nargin < 1 || isempty(outputFile)
    outputFile = 'sister_codebase.txt';
end
if nargin < 2 || isempty(rootDir)
    rootDir = pwd;
end

% Gather root-level files (avoids duplicating copied input files inside run folders)
allEntries = dir(rootDir);
fileList = {};

for k = 1:numel(allEntries)
    if allEntries(k).isdir
        continue;
    end

    name = allEntries(k).name;

    % Skip output file itself
    if strcmpi(name, outputFile)
        continue;
    end

    [~, baseName, ext] = fileparts(name);

    % Keep only .m scripts, .gitignore, and README files
    isMatlab = strcmpi(ext, '.m');
    isGitignore = strcmpi(name, '.gitignore');
    isReadme = startsWith(baseName, 'README', 'IgnoreCase', true);

    if isMatlab || isGitignore || isReadme
        fileList{end+1} = name; %#ok<AGROW>
    end
end

fileList = sort(fileList);

% Open output text file
fid = fopen(outputFile, 'w', 'n', 'UTF-8');
if fid == -1
    error('Could not open "%s" for writing.', outputFile);
end
cleanupObj = onCleanup(@() fclose(fid));

% 1. Write File List
fprintf(fid, '=== EXPORTED CORE FILES (%d) ===\n', numel(fileList));
for k = 1:numel(fileList)
    fprintf(fid, './%s\n', fileList{k});
end

% 2. Write File Contents
fprintf(fid, '\n=== FILE CONTENTS ===\n');
for k = 1:numel(fileList)
    relPath = fileList{k};
    fullPath = fullfile(rootDir, relPath);
    content = fileread(fullPath);
    fprintf(fid, '\n==================== %s ====================\n', relPath);
    fprintf(fid, '%s\n', content);
end

fprintf('Exported %d core files (.m, .gitignore, README) to "%s".\n', ...
    numel(fileList), outputFile);
end