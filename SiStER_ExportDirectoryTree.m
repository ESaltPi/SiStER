function SiStER_ExportDirectoryTree(outputFile, rootDir)
% SiStER_ExportDirectoryTree Exports the full repository directory tree
% (all folders, input files, and output files) plus the contents of all
% SiStER_Input_*.m files into a single text file (default: 'sister_tree_and_inputs.txt').
%
% Usage:
%   SiStER_ExportDirectoryTree()
%   SiStER_ExportDirectoryTree('sister_tree_and_inputs.txt')
%   SiStER_ExportDirectoryTree('sister_tree_and_inputs.txt', pwd)

if nargin < 1 || isempty(outputFile)
    outputFile = 'sister_tree_and_inputs.txt';
end
if nargin < 2 || isempty(rootDir)
    rootDir = pwd;
end

skipDirs = {'.git', '.svn', '.hg', '__pycache__'};
allEntries = dir(fullfile(rootDir, '**', '*'));

treePaths = {};
inputFiles = {};

for k = 1:numel(allEntries)
    name = allEntries(k).name;
    if strcmp(name, '.') || strcmp(name, '..')
        continue;
    end

    fullPath = fullfile(allEntries(k).folder, name);
    relPath = strrep(fullPath, [rootDir filesep], '');
    relPath = strrep(relPath, '\', '/');

    % Skip generated export files
    if strcmpi(name, outputFile) || strcmpi(name, 'sister_codebase.txt')
        continue;
    end

    % Skip hidden/version-control directories
    parts = strsplit(relPath, '/');
    if any(ismember(parts, skipDirs)) || any(startsWith(parts, '.'))
        if ~strcmp(name, '.gitignore')
            continue;
        end
    end

    if allEntries(k).isdir
        treePaths{end+1} = [relPath '/']; %#ok<AGROW>
    else
        treePaths{end+1} = relPath; %#ok<AGROW>
        % Collect all input files (root and archived copies in run folders)
        if startsWith(name, 'SiStER_Input_', 'IgnoreCase', true) && endsWith(name, '.m', 'IgnoreCase', true)
            inputFiles{end+1} = relPath; %#ok<AGROW>
        end
    end
end

treePaths = sort(treePaths);
inputFiles = sort(inputFiles);

% Open output text file
fid = fopen(outputFile, 'w', 'n', 'UTF-8');
if fid == -1
    error('Could not open "%s" for writing.', outputFile);
end
cleanupObj = onCleanup(@() fclose(fid));

% 1. Write Complete Directory Structure
fprintf(fid, '=== FULL DIRECTORY STRUCTURE ===\n');
for k = 1:numel(treePaths)
    fprintf(fid, './%s\n', treePaths{k});
end

% 2. Write Contents of All Input Files
fprintf(fid, '\n=== INPUT FILE CONTENTS (%d) ===\n', numel(inputFiles));
for k = 1:numel(inputFiles)
    relPath = inputFiles{k};
    fullPath = fullfile(rootDir, strrep(relPath, '/', filesep));
    content = fileread(fullPath);
    fprintf(fid, '\n==================== %s ====================\n', relPath);
    fprintf(fid, '%s\n', content);
end

fprintf('Exported %d directory entries and %d input files to "%s".\n', ...
    numel(treePaths), numel(inputFiles), outputFile);
end