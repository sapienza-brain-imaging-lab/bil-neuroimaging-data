function color = defaultLabelColors (n)
	arguments
		n(1,1)		double {mustBeInteger, mustBePositive}
	end
	
	persistent defaultColors
	if isempty(defaultColors)
		defaultColors = readtable(fullfile(fileparts(mfilename('fullpath')), 'defaultLabelColors.tsv'), ...
			'FileType', 'text', 'Delimiter', 'tab');
		defaultColors = table2array(defaultColors);
	end
	
	color = repmat(defaultColors, ceil(n / size(defaultColors,1)), 1);
	color = color(1:n,:);
	color(:,4) = 1;
end