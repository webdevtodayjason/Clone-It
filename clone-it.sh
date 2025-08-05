#!/bin/bash

# Clone-It - Website Cloning Tool
# A CLI script that provides a menu interface for cloning websites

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
    print_colored $CYAN "         🌐 CLONE-IT TOOL 🌐"
    print_colored $CYAN "========================================="
    echo
}

# Function to validate domain format
validate_domain() {
    local domain=$1
    # Basic domain validation (allows letters, numbers, dots, hyphens)
    if [[ $domain =~ ^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]; then
        return 0
    else
        return 1
    fi
}

# Function to create project directory
create_project_dir() {
    local domain=$1
    local project_dir="projects/${domain}"
    
    if [ ! -d "projects" ]; then
        mkdir -p "projects"
        print_colored $GREEN "✓ Created projects directory"
    fi
    
    if [ ! -d "$project_dir" ]; then
        mkdir -p "$project_dir"
        print_colored $GREEN "✓ Created directory: $project_dir"
    else
        print_colored $YELLOW "⚠ Directory already exists: $project_dir"
        echo -n "Do you want to continue? (y/N): "
        read -r continue_choice
        if [[ ! $continue_choice =~ ^[Yy]$ ]]; then
            return 1
        fi
    fi
    
    return 0
}

# Function to convert internal links to .html extension
convert_internal_links() {
    local project_dir=$1
    local domain=$2
    
    print_colored $BLUE "Converting internal links to .html..."
    
    # Find all HTML files and convert internal links
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|href=\"/$domain/\([^\"]*\)\([^\"/.]*\)\"\([ >]\)|href=\"/$domain/\1\2.html\"\3|g" \
        -e "s|href=\"/\([^\"]*\)\([^\"/.]*\)\"\([ >]\)|href=\"/\1\2.html\"\3|g" \
        -e "s|src=\"/$domain/\([^\"]*\)\([^\"/.]*\)\"\([ >]\)|src=\"/$domain/\1\2.html\"\3|g" \
        -e "s|src=\"/\([^\"]*\)\([^\"/.]*\)\"\([ >]\)|src=\"/\1\2.html\"\3|g" \
        {} \;
    
    # Also handle relative links without leading slash
    find "$project_dir" -type f -name '*.html' -exec sed -i '' \
        -e "s|href=\"\([^/\"]*[^\"/.]*\)\"\([ >]\)|href=\"\1.html\"\2|g" \
        {} \;
    
    print_colored $GREEN "✓ Internal links converted to .html extension"
}

# Function to run wget command with live output
clone_website() {
    local domain=$1
    local convert_option=$2
    local project_dir="projects/${domain}"
    local url="https://${domain}/"
    
    print_colored $BLUE "Starting website clone..."
    print_colored $YELLOW "Target: $url"
    print_colored $YELLOW "Destination: $project_dir"
    echo
    print_colored $CYAN "========== WGET OUTPUT =========="
    
    # Change to project directory and run wget
    cd "$project_dir" || {
        print_colored $RED "✗ Failed to change to project directory"
        return 1
    }
    
    # Run wget with the specified parameters
    wget --mirror -w 2 -p --html-extension --convert-links "$url"
    local wget_exit_code=$?
    
    # Return to original directory
    cd - > /dev/null
    
    echo
    print_colored $CYAN "========== END OUTPUT ==========="
    
    if [ $wget_exit_code -eq 0 ]; then
        print_colored $GREEN "✓ Website cloning completed successfully!"
        
        # Convert internal links if requested
        if [ "$convert_option" == "yes" ]; then
            convert_internal_links "$project_dir" "$domain"
        fi
        
        print_colored $GREEN "Files saved to: $project_dir"
    else
        print_colored $RED "✗ An error occurred during cloning (exit code: $wget_exit_code)"
        print_colored $YELLOW "The site may have been partially downloaded."
    fi
    
    return $wget_exit_code
}

# Function to show completion menu
show_completion_menu() {
    local domain=$1
    local project_dir="projects/${domain}"
    
    echo
    print_colored $CYAN "What would you like to do next?"
    echo "1) Clone another website"
    echo "2) Open project folder"
    echo "3) View project contents"
    echo "4) Exit"
    echo
    echo -n "Enter your choice (1-4): "
    read -r choice
    
    case $choice in
        1)
            main_menu
            ;;
        2)
            if command -v open >/dev/null 2>&1; then
                open "$project_dir"
                print_colored $GREEN "✓ Opening project folder in Finder..."
            elif command -v xdg-open >/dev/null 2>&1; then
                xdg-open "$project_dir"
                print_colored $GREEN "✓ Opening project folder..."
            else
                print_colored $YELLOW "Cannot open folder automatically. Location: $project_dir"
            fi
            show_completion_menu "$domain"
            ;;
        3)
            echo
            print_colored $CYAN "Contents of $project_dir:"
            ls -la "$project_dir"
            echo
            echo "Press Enter to continue..."
            read -r
            show_completion_menu "$domain"
            ;;
        4)
            print_colored $GREEN "Thank you for using Clone-It! 👋"
            exit 0
            ;;
        *)
            print_colored $RED "Invalid choice. Please try again."
            sleep 1
            show_completion_menu "$domain"
            ;;
    esac
}

# Main menu function
main_menu() {
    print_header
    
    print_colored $YELLOW "What are we cloning today? 🚀"
    echo
    echo -n "Enter the domain (e.g., example.com): "
    read -r domain
    
    # Remove protocol if user included it
    domain=$(echo "$domain" | sed 's|^https\?://||' | sed 's|/$||')
    
    # Validate domain
    if ! validate_domain "$domain"; then
        print_colored $RED "✗ Invalid domain format. Please enter a valid domain (e.g., example.com)"
        echo
        echo "Press Enter to try again..."
        read -r
        main_menu
        return
    fi
    
            print_colored $GREEN "✓ Valid domain: $domain"
            echo
            
            # Ask to convert internal links
            echo -n "Convert all internal links to .html? (Y/n): "
            read -r convert_links
            if [[ $convert_links =~ ^[Nn]$ ]]; then
                convert_links="no"
            else
                convert_links="yes"
            fi
            
            # Create project directory
            if ! create_project_dir "$domain"; then
                echo
                echo "Press Enter to return to menu..."
                read -r
                main_menu
                return
            fi
    
    echo
    echo "Ready to clone https://$domain/"
    echo "This will create a complete mirror of the website."
    echo
    echo -n "Proceed with cloning? (Y/n): "
    read -r proceed
    
    if [[ $proceed =~ ^[Nn]$ ]]; then
        print_colored $YELLOW "Cloning cancelled."
        echo
        echo "Press Enter to return to menu..."
        read -r
        main_menu
        return
    fi
    
    # Start cloning
    clone_website "$domain" "$convert_links"
    
    # Show completion menu
    show_completion_menu "$domain"
}

# Check if wget is installed
check_dependencies() {
    if ! command -v wget >/dev/null 2>&1; then
        print_colored $RED "✗ Error: wget is not installed"
        echo
        echo "Please install wget first:"
        print_colored $YELLOW "  macOS: brew install wget"
        print_colored $YELLOW "  Ubuntu/Debian: sudo apt-get install wget"
        print_colored $YELLOW "  CentOS/RHEL: sudo yum install wget"
        echo
        exit 1
    fi
}

# Main execution
main() {
    # Check dependencies
    check_dependencies
    
    # Start the main menu
    main_menu
}

# Run the script
main "$@"
