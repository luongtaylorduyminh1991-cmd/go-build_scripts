#!/bin/bash

# =========================================================
# CREDENTIALS & SEEDING
# =========================================================
if [ -f "$HOME/.secrets" ]; then
    source "$HOME/.secrets"
else
    echo "File .secrets not found in $HOME"
fi

if [ -f "$(pwd)/.secrets" ]; then
    source "$(pwd)/.secrets"
else
    echo "File .secrets not found in $(pwd)"
fi

# Terminal colors for inline tracking
BLD=$(tput bold)
RST=$(tput sgr0)
RED=$RST$(tput setaf 1)
GRN=$RST$(tput setaf 2)
BLD_GRN=$RST$BLD$(tput setaf 2)
CYN=$RST$(tput setaf 6)

# =========================================================
# CONFIGURATION
# =========================================================
DEVICE_CODE="Mi8937_4_19"
BUILD_TARGET="ProjectSakura"
ANDROID_VERSION="16.3"

# SHELL CONFIGURATION
export TZ="Asia/Kolkata"
export BUILD_USERNAME=alpha269
export BUILD_HOSTNAME=crave
export BUILD_BROKEN_MISSING_REQUIRED_MODULES=true
export TARGET_BOOT_ANIMATION_RES=720

# =========================================================
# TELEGRAM FUNCTIONS
# =========================================================

# Function to safely format and send a text message to Telegram (MarkdownV2)
send_telegram() {
  local chat_id="$1"
  local message="$2"

  # 1. Escape characters required by MarkdownV2 that are NOT meant to be formatters.
  local escaped_message=$(echo "$message" | sed \
    -e 's/\*/\*TEMP\*/g' \
    -e 's/_/\_TEMP\_/g' \
    -e 's/\[/\\[/g' \
    -e 's/\]/\\]/g' \
    -e 's/(/\\(/g' \
    -e 's/)/\\)/g' \
    -e 's/~/\\~/g' \
    -e 's/`/\`/g' \
    -e 's/>/\\>/g' \
    -e 's/#/\\#/g' \
    -e 's/+/\\+/g' \
    -e 's/-/\\-/g' \
    -e 's/=/\\=/g' \
    -e 's/|/\\|/g' \
    -e 's/{/\\{/g' \
    -e 's/}/\\}/g' \
    -e 's/\./\\./g' \
    -e 's/!/\\!/g')

  # 2. Revert the temporary placeholders for formatting characters
  local re_escaped_message=$(echo "$escaped_message" | sed \
    -e 's/\*TEMP\*/\*/g' \
    -e 's/\_TEMP\_/\_/g')
  
  # 3. URL encode special characters for transmission
  local encoded_message=$(echo "$re_escaped_message" | sed \
    -e 's/%/%25/g' \
    -e 's/&/%26/g' \
    -e 's/+/%2b/g' \
    -e 's/ /%20/g' \
    -e 's/\"/%22/g' \
    -e 's/'"'"'/%27/g' \
    -e 's/\n/%0A/g')
    
  echo -e "\n[$(date '+%Y-%m-%d %H:%M:%S')] Sending message to Telegram (${chat_id})"
  curl -s -X POST "https://api.telegram.org/bot$TG_BOT_TOKEN/sendMessage" \
    -d "chat_id=${chat_id}" \
    -d "text=${encoded_message}" \
    -d "parse_mode=MarkdownV2" \
    -d "disable_web_page_preview=true" > /dev/null
}

send_telegram_file() {
  local chat_id="$1"
  local file_path="$2"
  local caption="$3"

  if [ ! -f "$file_path" ]; then
    echo "Error: File $file_path not found!"
    return 1
  fi

  echo -e "\n[$(date '+%Y-%m-%d %H:%M:%S')] Sending document to Telegram (${chat_id})"

  curl -s -X POST "https://api.telegram.org/bot$TG_BOT_TOKEN/sendDocument" \
    -F "chat_id=${chat_id}" \
    -F "document=@${file_path}" \
    -F "caption=${caption}" \
    -F "parse_mode=MarkdownV2" > /dev/null
}

# Function to format total seconds into HH:MM:SS string
format_duration() {
    local T=$1
    local H=$((T/3600))
    local M=$(( (T%3600)/60 ))
    local S=$((T%60))
    printf "%02d hours, %02d minutes, %02d seconds" $H $M $S
}

# =========================================================
# BUILD & UPLOAD LOGIC
# =========================================================

start_build_process() {

    # --- STEP 1: START TIMER AND SEND INITIAL NOTIFICATION ---
    START_TIME=$(date +%s)

    local initial_msg="⚙️ *ROM Build Started!*
*ROM:* $BUILD_TARGET
*Android:* $ANDROID_VERSION
*Device:* $DEVICE_CODE
*Start Time:* $(date '+%Y-%m-%d %H:%M:%S %Z')"
    send_telegram "$TG_BUILD_CHAT_ID" "$initial_msg"
    echo "Build Started at $(date '+%Y-%m-%d %H:%M:%S')"

    # --- STEP 2: BUILD COMMANDS ---
    . build/envsetup.sh
    echo "Environment setup success."

    lunch lineage_Mi8937_4_19-bp4a-userdebug
    echo "Lunch command executed."

    echo "========================="
    echo "Starting ROM Compilation..."
    echo "========================="
    m bacon -j$(nproc --all) 2>&1 | tee log.txt

    BUILD_STATUS=$? # Capture exit code immediately

    # --- STEP 3: DURATION ANALYSIS & STATUS CODES ---
    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))
    DURATION_FORMATTED=$(format_duration $DURATION)
    
    if [[ $BUILD_STATUS -eq 0 ]]; then
        local status_icon="✅"
        local status_text="Success"
        LOG_FILE="log.txt"
    else
        local status_icon="❌"
        local status_text="Failure (Exit Code: $BUILD_STATUS)"
        LOG_FILE="out/error.log"
    fi

    # Final Compilation Summary Message
    local final_msg="${status_icon} *Build Finished!*
*ROM:* $BUILD_TARGET
*Android:* $ANDROID_VERSION
*Device:* $DEVICE_CODE
*Duration:* $DURATION_FORMATTED
*Status:* $status_text"
    send_telegram "$TG_BUILD_CHAT_ID" "$final_msg"

    # Send relevant build or error log
    if [[ -f "$LOG_FILE" ]]; then
        send_telegram_file "$TG_BUILD_CHAT_ID" "$LOG_FILE"
    else
        send_telegram "$TG_BUILD_CHAT_ID" "⚠️ Warning: Log file ${LOG_FILE} not found."
    fi

    # --- STEP 4: INTEGRATED GOFILE UPLOAD STRATEGY ---
    if [[ $BUILD_STATUS -eq 0 ]]; then
        echo -e "\n${BLD_GRN}Build successful. Searching for Target ZIP...${RST}"
        
        # Locate target ZIP based on variables
        TARGET_ZIP=$(ls out/target/product/${DEVICE_CODE}/*${DEVICE_CODE}*.zip 2>/dev/null | head -n 1)

        if [[ -f "$TARGET_ZIP" ]]; then
            FILENAME="${TARGET_ZIP##*/}"
            FILESIZE=$(du -h "$TARGET_ZIP" | cut -f1)
            GOMD5=$(md5sum "$TARGET_ZIP" | cut -d' ' -f1)

            # 1. Fetch optimal Gofile server
            echo -e "${CYN}Fetching best server from Gofile...${RST}"
            BEST_SERVER=$(curl -s https://api.gofile.io/servers | grep -oP '(?<="name":")[^"]*' | head -n 1)
            [ -z "$BEST_SERVER" ] && BEST_SERVER="store3"

            # 2. Handle Gofile Upload
            echo -e "${BLD_GRN}Uploading $FILENAME ($FILESIZE) to Gofile...${RST}"
            RESPONSE_GO=$(curl -# -F "file=@$TARGET_ZIP" "https://${BEST_SERVER}.gofile.io/contents/uploadfile")
            GOLINK=$(echo "$RESPONSE_GO" | grep -oP '"downloadPage":"\K[^"]+')

            # 3. Process Verification & Post Upload Link Complete Telegram Card
            if [[ -n "$GOLINK" ]]; then
                echo -e "${BLD_GRN}✅ Upload Complete!${RST}"
                echo -e "${BLD}Download Page: ${CYN}${GOLINK}${RST}"

                upload_success_msg="📦 *Upload Complete!*

*File:* \`$FILENAME\`
*Size:* \`$FILESIZE\`
*MD5:* \`$GOMD5\`

🔗 *Link:* $GOLINK"
                
                send_telegram "$TG_BUILD_CHAT_ID" "$upload_success_msg"
            else
                echo "${RED}❌ Upload failed verification!${RST}"
                send_telegram "$TG_BUILD_CHAT_ID" "❌ *Error:* Gofile mirror failed to upload correctly."
            fi
        else
            echo "${RED}Error: Build claimed success, but target zip was not found in directory.${RST}"
            send_telegram "$TG_BUILD_CHAT_ID" "⚠️ *Warning:* Build script reported success, but no output zip was found to upload."
        fi
    else
        echo "Build failed. Skipping upload phase."
    fi

    # Display error log tail locally in terminal environment
    if [ -f "out/error.log" ]; then
        echo "Here is your error:"
        cat out/error.log
    fi
}

# =========================================================
# MAIN EXECUTION
# =========================================================
start_build_process
