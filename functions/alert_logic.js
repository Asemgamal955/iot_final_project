'use strict';

// Send one alert on a transition into the detected state, not every update.
exports.shouldNotify = (before, after) => before !== true && after === true;
