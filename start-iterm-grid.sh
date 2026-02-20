#!/bin/bash
# Opens iTerm2 with a 3x2 grid (3 columns, 2 rows = 6 panes)
# All panes open in the current working directory.

DIR="$(pwd)"

osascript <<EOF
tell application "iTerm2"
    activate

    -- Create a new window with the first session
    set newWindow to (create window with default profile)

    tell current session of current tab of newWindow
        -- Set the starting directory
        write text "cd \"$DIR\" && clear"

        -- Split into 3 columns: split right twice
        set col2 to (split vertically with default profile)
        tell col2
            write text "cd \"$DIR\" && clear"
            set col3 to (split vertically with default profile)
            tell col3
                write text "cd \"$DIR\" && clear"
            end tell
        end tell

        -- Now split each of the 3 columns horizontally to make row 2
        -- Split the first column (current session is col1)
        set row2col1 to (split horizontally with default profile)
        tell row2col1
            write text "cd \"$DIR\" && clear"
        end tell
    end tell

    -- Split col2 horizontally
    tell col2
        set row2col2 to (split horizontally with default profile)
        tell row2col2
            write text "cd \"$DIR\" && clear"
        end tell
    end tell

    -- Split col3 horizontally
    tell col3
        set row2col3 to (split horizontally with default profile)
        tell row2col3
            write text "cd \"$DIR\" && clear"
        end tell
    end tell

end tell
EOF
