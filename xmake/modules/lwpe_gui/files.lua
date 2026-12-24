-- Skips the write when the file already has this text, so its mtime stays and nothing rebuilds.
function write_if_changed(file, text)
    if os.isfile(file) and io.readfile(file) == text then
        return
    end
    io.writefile(file, text)
end
