#!/bin/bash

# Fix Links Utility for Clone-It
# Converts internal links to .html extension in already-cloned websites

# Colors for better UI
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Function to print colored text
print_colored() {
    local color=$1
    local text=$2
    echo -e "${color}${text}${NC}"
}

# Function to print the header
print_header() {
    clear
    print_colored $CYAN "========================================="
    print_colored $CYAN "      🔧 CLONE-IT LINK FIXER 🔧"
    print_colored $CYAN "========================================="
    echo
}

# Function to convert internal links to .html extension
convert_internal_links() {
    local project_dir=$1
    local domain=$2
    local backup_option=$3
    
    if [ ! -d "$project_dir" ]; then
        print_colored $RED "✗ Directory not found: $project_dir"
        return 1
    fi
    
    print_colored $BLUE "Converting internal links to .html..."
    print_colored $YELLOW "Processing directory: $project_dir"
    
    # Create backup if requested
    if [ "$backup_option" == "yes" ]; then
        backup_dir="${project_dir}_backup_$(date +%Y%m%d_%H%M%S)"
        print_colored $BLUE "Creating backup: $backup_dir"
        cp -r "$project_dir" "$backup_dir"
        print_colored $GREEN "✓ Backup created"
    fi
    
    # Count HTML files
    html_count=$(find "$project_dir" -type f -name '*.html' | wc -l | tr -d ' ')
    print_colored $BLUE "Found $html_count HTML files to process"
    
    if [ "$html_count" -eq 0 ]; then
        print_colored $YELLOW "⚠ No HTML files found in directory"
        return 0
    fi
    
    # Convert absolute paths with domain
    print_colored $BLUE "Converting absolute paths with domain..."
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|href=\"/$domain/\\([^\"]*\\)\\([^\"/\\.]*\\)\"\\([ >]\\)|href=\"/$domain/\\1\\2.html\"\\3|g" \
        -e "s|src=\"/$domain/\\([^\"]*\\)\\([^\"/\\.]*\\)\"\\([ >]\\)|src=\"/$domain/\\1\\2.html\"\\3|g" \
        {} \;
    
    # Convert absolute paths without domain
    print_colored $BLUE "Converting absolute paths..."
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|href=\"/\\([^\"]*\\)\\([^\"/\\.]*\\)\"\\([ >]\\)|href=\"/\\1\\2.html\"\\3|g" \
        -e "s|src=\"/\\([^\"]*\\)\\([^\"/\\.]*\\)\"\\([ >]\\)|src=\"/\\1\\2.html\"\\3|g" \
        {} \;
    
    # Convert relative paths (more careful to avoid breaking existing .html links)
    print_colored $BLUE "Converting relative paths..."
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|href=\"\\([^/\"]*[^\"/\\.]*\\)\"\\([ >]\\)|href=\"\\1.html\"\\2|g" \
        {} \;
    
    # Fix double .html extensions that might have been created
    print_colored $BLUE "Cleaning up double extensions..."
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|\\.html\\.html|\\.html|g" \
        {} \;
    
    # Fix links that already had .html and got another one
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|href=\"\\([^\"]*\\)\\.html\\.html\"|href=\"\\1.html\"|g" \
        -e "s|src=\"\\([^\"]*\\)\\.html\\.html\"|src=\"\\1.html\"|g" \
        {} \;
    
    print_colored $GREEN "✓ Internal links converted to .html extension"
    print_colored $GREEN "✓ Processed $html_count HTML files"
    
    return 0
}

# Function to show available projects
show_projects() {
    if [ ! -d "projects" ]; then
        print_colored $YELLOW "⚠ No projects directory found"
        return 1
    fi
    
    print_colored $CYAN "Available projects:"
    local count=0
    for dir in projects/*/; do
        if [ -d "$dir" ]; then
            basename "$dir"
            ((count++)
        fi
    done
    
    if [ $count -eq 0 ]; then
        print_colored $YELLOW "⚠ No projects found in projects/ directory"
        return 1
    fi
    
    return 0
}

# Main menu function
main_menu() {
    print_header
    
    print_colored $YELLOW "Fix internal links in cloned websites 🔧"
    echo
    
    # Show available projects
    if ! show_projects; then
        echo
        print_colored $RED "No projects found. Clone a website first using clone-it.sh"
        exit 1
    fi
    
    echo
    echo -n "Enter the domain/project name: "
    read -r domain
    
    local project_dir="projects/${domain}"
    
    if [ ! -d "$project_dir" ]; then
        print_colored $RED "✗ Project not found: $project_dir"
        echo
        echo "Press Enter to try again..."
        read -r
        main_menu
        return
    fi
    
    print_colored $GREEN "✓ Found project: $project_dir"
    echo
    
    # Ask about backup\n    echo -n \"Create backup before modifying files? (Y/n): \"\n    read -r backup_choice\n    if [[ $backup_choice =~ ^[Nn]$ ]]; then\n        backup_choice=\"no\"\n    else\n        backup_choice=\"yes\"\n    fi\n    \n    echo\n    print_colored $YELLOW \"Ready to convert internal links to .html extension\"\n    echo \"This will modify HTML files in: $project_dir\"\n    if [ \"$backup_choice\" == \"yes\" ]; then\n        print_colored $GREEN \"✓ Backup will be created\"\n    else\n        print_colored $YELLOW \"⚠ No backup will be created\"\n    fi\n    echo\n    echo -n \"Proceed with link conversion? (Y/n): \"\n    read -r proceed\n    \n    if [[ $proceed =~ ^[Nn]$ ]]; then\n        print_colored $YELLOW \"Link conversion cancelled.\"\n        echo\n        echo \"Press Enter to return to menu...\"\n        read -r\n        main_menu\n        return\n    fi\n    \n    # Start conversion\n    if convert_internal_links \"$project_dir\" \"$domain\" \"$backup_choice\"; then\n        echo\n        print_colored $GREEN \"🎉 Link conversion completed successfully!\"\n    else\n        echo\n        print_colored $RED \"✗ Link conversion failed\"\n    fi\n    \n    echo\n    echo \"Press Enter to continue...\"\n    read -r\n    main_menu\n}\n\n# Direct mode (for command line usage)\ndirect_mode() {\n    local domain=$1\n    local project_dir=\"projects/${domain}\"\n    \n    if [ ! -d \"$project_dir\" ]; then\n        print_colored $RED \"✗ Project not found: $project_dir\"\n        exit 1\n    fi\n    \n    print_colored $BLUE \"Converting links for: $domain\"\n    \n    if convert_internal_links \"$project_dir\" \"$domain\" \"yes\"; then\n        print_colored $GREEN \"🎉 Link conversion completed successfully!\"\n    else\n        print_colored $RED \"✗ Link conversion failed\"\n        exit 1\n    fi\n}\n\n# Main execution\nmain() {\n    if [ $# -eq 1 ]; then\n        # Direct mode with domain argument\n        direct_mode \"$1\"\n    else\n        # Interactive mode\n        main_menu\n    fi\n}\n\n# Run the script\nmain \"$@\"
