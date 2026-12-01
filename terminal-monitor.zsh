#!/usr/bin/zsh

autoload -Uz add-zsh-hook

# Writing an activity or evidence record
function terminal_monitor_write_log() {
    emulate -L zsh

    local log_type="$1"
    local command_text="$2"

    local timestamp
    local current_date
    local original_uid
    local effective_uid
    local original_user
    local effective_user
    local working_directory
    local log_file

    # Obtaining the current date and time
    timestamp=$(date '+%d/%m/%Y - %H:%M:%S')
    current_date=$(date '+%Y-%m-%d')

    # Obtaining user identifiers
    original_uid=$(< /proc/self/loginuid)
    effective_uid=$EUID

    # Resolving user identifiers
    original_user=$(getent passwd "$original_uid" | cut -d ':' -f 1)
    effective_user=$(getent passwd "$effective_uid" | cut -d ':' -f 1)

    # Validating usernames
    [[ -z "$original_user" ]] && original_user="unknown"
    [[ -z "$effective_user" ]] && return 1

    # Obtaining the current working directory
    working_directory="${PWD:A}"

    # Writing the corresponding log record
    (
        umask 077

        case "$log_type" in
            activity)
                log_file="/opt/terminal-monitor/logs/${effective_user}/${current_date}.log"

                printf '[%s] [%s] [%s] [%s] [%s]\n' \
                  "$timestamp" \
                  "$original_user" \
                  "$effective_user" \
                  "$working_directory" \
                  "$command_text" >> "$log_file"
                ;;
            evidence)
                log_file="/opt/terminal-monitor/logs/${effective_user}/${current_date}-evidence.log"

                printf '[%s] [%s] [%s] [%s] [%s]\n' \
                    "$timestamp" \
                    "$original_user" \
                    "$effective_user" \
                    "$command_text" \
                    "$working_directory" >> "$log_file"
                ;;

            *)
                return 1
                ;;
        esac
    )
}

# Recording interactive activity metadata
function terminal_monitor_preexec() {
    emulate -L zsh

    local command_text="$1"

    case "$command_text" in
        *) terminal_monitor_write_log activity "$command_text" ;;
    esac
}

# Executing and recording explicitly selected commands
function evidence() {
    emulate -L zsh

    if (( $# == 0 )); then
        printf 'Usage: evidence <command> [arguments]\n'
        return 1
    fi

    local command_text

    # Preserving command arguments
    command_text="${(j: :)${(q)@}}"

    # Recording the selected command
    terminal_monitor_write_log evidence "$command_text" || return 1

    # Executing the command
    "$@"
}

function terminal-monitor() {
    emulate -L zsh

    case "$1" in
        start)
            if (( ${preexec_functions[(I)terminal_monitor_preexec]} )); then
                printf '[i] Terminal Monitor is already running.\n'
                return 0
            fi

            add-zsh-hook preexec terminal_monitor_preexec

            printf '[+] Terminal Monitor started.\n'
            ;;

        stop)
            add-zsh-hook -d preexec terminal_monitor_preexec

            printf '[+] Terminal Monitor stopped.\n'
            ;;

        status)
            if (( ${preexec_functions[(I)terminal_monitor_preexec]} )); then
                printf '[+] Terminal Monitor is running.\n'
            else
                printf '[-] Terminal Monitor is stopped.\n'
            fi
            ;;

        restart)
           add-zsh-hook -d preexec terminal_monitor_preexec
           source /opt/terminal-monitor/terminal-monitor.zsh
           add-zsh-hook preexec terminal_monitor_preexec
           ;;

        *)
            printf 'Usage: terminal-monitor {start|stop|status|restart}\n'
            return 1
            ;;
    esac
}
