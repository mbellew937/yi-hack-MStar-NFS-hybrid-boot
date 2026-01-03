var APP = APP || {};

APP.nfs = (function($) {

    function init() {
        registerEventHandler();
        fetchConfigs();
    }

    function registerEventHandler() {
        $(document).on("click", '#button-save', function(e) {
            saveConfig();
        });
        $(document).on("click", '#button-test', function(e) {
            testConnection();
        });
        $(document).on("click", '#button-status', function(e) {
            getStatus();
        });
    }

    function fetchConfigs() {
        var loadingStatusElem = $('#loading-status');
        loadingStatusElem.text("Loading...");

        $.ajax({
            type: "GET",
            url: 'cgi-bin/get_configs.sh?conf=nfs',
            dataType: "json",
            success: function(response) {
                loadingStatusElem.fadeOut(500);

                $.each(response, function(key, state) {
                    if (key == "NFS_SERVER" || key == "NFS_PATH" || key == "NFS_OPTS" || 
                        key == "NFS_OVERLAY_TARGETS" || key == "NFS_RECORDINGS_PATH" ||
                        key == "NFS_RETRY_COUNT" || key == "NFS_RETRY_DELAY") {
                        $('input[type="text"][data-key="' + key + '"]').prop('value', state);
                        $('input[type="number"][data-key="' + key + '"]').prop('value', state);
                    } else if (key == "NFS_FALLBACK") {
                        $('select[data-key="' + key + '"]').prop('value', state);
                    } else {
                        $('input[type="checkbox"][data-key="' + key + '"]').prop('checked', state === 'yes');
                    }
                });
            },
            error: function(response) {
                loadingStatusElem.text("Error loading configuration");
            }
        });
    }

    function saveConfig() {
        var saveStatusElem;
        
        if ($('#save-status').length == 0) {
            $('#button-save').parent().append('<span id="save-status"></span>');
        }
        
        saveStatusElem = $('#save-status');
        saveStatusElem.text(" Saving...");

        var configData = {};
        
        $('input[type="text"][data-key]').each(function() {
            configData[$(this).attr("data-key")] = $(this).val();
        });
        
        $('input[type="number"][data-key]').each(function() {
            configData[$(this).attr("data-key")] = $(this).val();
        });
        
        $('select[data-key]').each(function() {
            configData[$(this).attr("data-key")] = $(this).val();
        });
        
        $('input[type="checkbox"][data-key]').each(function() {
            configData[$(this).attr("data-key")] = $(this).prop('checked') ? "yes" : "no";
        });

        $.ajax({
            type: "POST",
            url: 'cgi-bin/set_configs.sh?conf=nfs',
            data: configData,
            success: function(response) {
                saveStatusElem.text(" Saved! Reboot to apply.");
            },
            error: function(response) {
                saveStatusElem.text(" Error saving configuration");
            }
        });
    }

    function testConnection() {
        var statusElem = $('#status-output');
        var contentElem = $('#status-content');
        
        statusElem.show();
        contentElem.text("Testing NFS connection...");

        $.ajax({
            type: "GET",
            url: 'cgi-bin/nfs_test.sh',
            success: function(response) {
                contentElem.text(response);
            },
            error: function(response) {
                contentElem.text("Error testing connection");
            }
        });
    }

    function getStatus() {
        var statusElem = $('#status-output');
        var contentElem = $('#status-content');
        
        statusElem.show();
        contentElem.text("Loading status...");

        $.ajax({
            type: "GET",
            url: 'cgi-bin/nfs_status.sh',
            success: function(response) {
                contentElem.text(response);
            },
            error: function(response) {
                contentElem.text("Error getting status");
            }
        });
    }

    return {
        init: init
    };

})(jQuery);
