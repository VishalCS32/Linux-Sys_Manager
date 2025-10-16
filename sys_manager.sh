#!/bin/bash

root() {
	if [ "$EUID" -ne 0 ]; then
		err "Please run as root or with sudo."
		exit 1
	fi
}

add_users() {
	file="$1"
	[ ! -f "$file" ] && "File not found: $file" && exit 1

	"Adding users from $file...."
	while read -r user; do
		[ -z "$user" ] && continue
		if id "$user" &>/dev/null; then
			"User $user already exists."
		else
			useradd -m "$user" && ok "User $user created." || err "Failed to add $user"
		fi
	done < "$file"
}

setup_projects() {
	user="$1"
	num="$2"

	[ -z "$user" ] || [ -z "$num" ] && "Usage: setup_projects <user> <count>" && exit 1
	! id "$user" &>/dev/null && "User $user does not exist." && exit 1

	base="/home/$user/projects"
	mkdir -p "$base"

	for i in $(seq 1 "$num"); do
		dir="$base/project$i"
		mkdir -p "$dir"
		echo "Project $i created on $(date)" > "$dir/README.txt"
		chmod 755 "$dir"
		chmod 640 "$dir/README.txt"
		chmod -R "$user:$user" "$dir"
		"Created $dir"
	done
} 

sys_report() {
	out="$1"
	[ -z "$out" ] && "Usage: sys_report <output_file> && exit 1"

	{
		echo "===== System Report ($(date)) ====="
		echo -e "\nDisk Usage: "; df -h
		echo -e "\nMemory Info: "; free -h
		echo -e "\nCPU Info: "; lscpu | head -n 10
		echo -e "\nTop 5 Memory Processes: "; ps aux --sort=-%mem | head -6
		echo -e "\nTop 5 CPU Processes: "; ps aux --sort=-%cpu | head -6
	} > "$out"

	"Report saved to $out"
}

process_manage() {
	user="$1"; action="$2"

	case "$action" in
		list_zombies)
			"Zombie Processes: "; ps eo pid;ppid,stat,cmd | awk "$3~/Z/";;
		list_stopped)
			"Stopped Processes for $user: "; ps -i "$user" -o pid,stat,cmd | awk '#2~/Z/';;
		kill_zombies)
			"Zombie processes cannot be killed directly (wait for parent).";;
		kill_stopped)
			"Killing stopped processes for $user..."
			ps -u "$user" -o pid=,stat= | awk '$2~/T/{print $1}' | xargs -r kill -9
			"Stopped processes killed."
			;;
		*)
			"Actions: list_zombies | list_stopped | kill_zombies | kill_stopped"
			;;
	esac
}

perm_owner() {
	user="$1"; path="$2"; perm="$3"; owner="$4"; group="$5"
	[ ! -e "$path" ] && "Path not found: $path" && exit 1

	chmod -R "$perm" "$path" && chown -R "$owner:group" "$path"
	"Updated $path --> perm=$perm, owner=$owner:group"
}

show_help() {
	cat <<EOF
Usage: ./sys_manager.sh <mode> [args]

Modes:
  add_users <file>                 - Add users from a file (one per line)
  setup_projects <user> <count>    - Create numbered projects in /home/<user>/projects
  sys_report <output_file>         - Generate system info report
  process_manage <user> <action>   - Manage processes (list_zombies, list_stopped, kill_stopped)
  perm_owner <user> <path> <perm> <owner> <group> - Change permissions and ownership
  help                             - Show this menu

Examples:
  ./sys_manager.sh add_users users.txt
  ./sys_manager.sh setup_projects inav 3
  ./sys_manager.sh sys_report report.txt
  ./sys_manager.sh process_manage bob list_stopped
  ./sys_manager.sh perm_owner vishal /home/vishal/projects 755 vishal vishal
EOF
}

[ $# -lt 1 ] && show_help && exit 1

mode="$1"; shift

case "$mode" in
	add_users)		root; add_users "$@";;
	setup_projects)		root; setup_projects "$@";;
	sys_report)		sys_report "$@";;
	process_manage)		root; process_manage "$@";;
	perm_owner)		root; perm_owner "$@";;
	help|--help|-h)		show_help;;
	*) "Unkown mode: $mode"; show_help;;

esac

